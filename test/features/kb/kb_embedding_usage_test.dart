import 'package:creative_kb/core/db/app_setting_keys.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/core/tasks/cost_estimator.dart';
import 'package:creative_kb/core/tasks/task_runner_provider.dart';
import 'package:creative_kb/features/kb/providers/kb_providers.dart';
import 'package:creative_kb/features/kb/services/kb_ai_gateway_impl.dart';
import 'package:creative_kb/features/kb/services/kb_embedding_config.dart';
import 'package:creative_kb/features/kb/services/kb_vector_task.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Keys extends SecureKeys {
  @override
  Future<String?> read(String keyRef) async => 'private-api-key';
}

class _LegacyClient implements LlmClient {
  int calls = 0;
  Object? failure;
  List<List<double>> vectors = [
    [1, 0],
  ];

  @override
  Future<List<List<double>>> embed({
    required ProviderConfig provider,
    required String model,
    required List<String> texts,
  }) async {
    calls++;
    expect(provider.name, 'selected-provider');
    expect(model, 'selected-embedding');
    if (failure case final error?) throw error;
    return vectors;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _UsageClient extends _LegacyClient implements EmbeddingUsageClient {
  @override
  Future<EmbeddingResult> embedWithUsage({
    required ProviderConfig provider,
    required String model,
    required List<String> texts,
  }) async => EmbeddingResult(
    vectors: await super.embed(provider: provider, model: model, texts: texts),
    usage: const UsageInfo(inputTokens: 29, outputTokens: 0),
  );
}

void main() {
  late AppDatabase db;
  late _LegacyClient client;

  setUp(() async {
    db = AppDatabase.inMemory();
    client = _LegacyClient();
    final providerId = await db.providersDao.add(
      ProvidersCompanion.insert(
        name: 'selected-provider',
        baseUrl: 'https://example.invalid/v1',
        presetCode: 'custom',
        keyRef: const Value('key-ref'),
      ),
    );
    await KbEmbeddingConfigResolver.save(
      db,
      providerId: providerId,
      model: 'selected-embedding',
    );
    await CostEstimator(db).save([
      const ModelPrice(
        model: 'selected-embedding',
        inputPerMillion: 2,
        outputPerMillion: 8,
      ),
    ]);
  });
  tearDown(() => db.close());

  Future<List<double>> embed({String model = 'selected-embedding'}) =>
      LlmClientKbAiGateway(
        db,
        client: client,
        secureKeys: _Keys(),
      ).embed(model: model, text: '123456789');

  test('仅配置嵌入模型也可运行队列，一次请求只记一行用量', () async {
    final id = await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(entryName: '测试资料', categoryPath: '未分类'),
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        kbAiGatewayProvider.overrideWithValue(
          LlmClientKbAiGateway(db, client: client, secureKeys: _Keys()),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(kbQueueBridgeProvider);
    final runner = container.read(taskRunnerProvider);
    final taskId = await runner.enqueue(
      module: 'kb',
      taskType: KbVectorTaskService.taskType,
      payload: {'entryId': id, 'model': 'selected-embedding'},
    );
    expect((await runner.whenFinished(taskId)).status, QueueTaskStatus.success);
    expect(await db.embeddingsDao.byEntry(id), isNotNull);
    final rows = await db.usageLogDao.recent();
    expect(rows, hasLength(1));
    expect(rows.single.model, 'selected-embedding');
    expect(rows.single.inputTokens, greaterThan(0));
  });

  test(
    'direct search gateway accounts legacy client using input estimate',
    () async {
      expect(await embed(), [1, 0]);
      final row = (await db.usageLogDao.recent()).single;
      expect(row.module, 'kb');
      expect(row.taskType, 'kb_embed');
      expect(row.providerName, 'selected-provider');
      expect(row.model, 'selected-embedding');
      expect(row.status, UsageStatus.ok);
      expect(row.inputTokens, 3);
      expect(row.outputTokens, 0);
      expect(row.costEstimate, closeTo(0.000006, 1e-12));
      expect(row.error, isNull);
      expect(client.calls, 1);
    },
  );

  test('optional usage takes precedence and ignores chat output cap', () async {
    client = _UsageClient();
    await db.appSettingsDao.set(AppSettingKeys.singleTaskMaxTokens, '1');
    await embed();
    final row = (await db.usageLogDao.recent()).single;
    expect(row.inputTokens, 29);
    expect(row.outputTokens, 0);
    expect(row.costEstimate, closeTo(0.000058, 1e-12));
    expect(client.calls, 1);
  });

  test(
    'daily quota blocks next direct call before contacting client',
    () async {
      await db.appSettingsDao.set(AppSettingKeys.dailyMaxTokens, '3');
      await embed();
      await expectLater(embed(), throwsA(isA<KbQuotaExceededException>()));
      expect(client.calls, 1);
      final rows = await db.usageLogDao.recent();
      expect(rows, hasLength(2));
      expect(rows.first.status, UsageStatus.blocked);
      expect(rows.first.providerName, 'selected-provider');
      expect(rows.first.model, 'selected-embedding');
      expect(rows.first.inputTokens, 0);
      expect(rows.first.outputTokens, 0);
      expect(rows.first.error, contains('额度'));
    },
  );

  test('failure is accounted without exposing key or request text', () async {
    client.failure = LlmAuthException('private-api-key 123456789');
    await expectLater(
      embed(),
      throwsA(
        isA<LlmException>().having(
          (error) => error.toString(),
          'sanitized error',
          allOf(
            isNot(contains('private-api-key')),
            isNot(contains('123456789')),
          ),
        ),
      ),
    );
    final row = (await db.usageLogDao.recent()).single;
    expect(row.status, UsageStatus.error);
    expect(row.providerName, 'selected-provider');
    expect(row.model, 'selected-embedding');
    expect(row.inputTokens, 3);
    expect(row.costEstimate, closeTo(0.000006, 1e-12));
    expect(row.error, isNot(contains('private-api-key')));
    expect(row.error, isNot(contains('123456789')));
  });

  test('invalid vectors still account returned HTTP usage', () async {
    client = _UsageClient()..vectors = [];
    await expectLater(embed(), throwsA(isA<LlmException>()));
    final row = (await db.usageLogDao.recent()).single;
    expect(row.status, UsageStatus.error);
    expect(row.inputTokens, 29);
  });

  test('model mismatch still refuses request before calling client', () async {
    await expectLater(
      embed(model: 'old-model'),
      throwsA(isA<KbAiNotConfiguredException>()),
    );
    expect(client.calls, 0);
    expect(await db.usageLogDao.recent(), isEmpty);
  });

  test('Key 无效属不可重试错误：队列只请求一次', () async {
    client.failure = LlmAuthException('bad key');
    final entryId = await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(entryName: '测试资料', categoryPath: '未分类'),
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        kbAiGatewayProvider.overrideWithValue(
          LlmClientKbAiGateway(db, client: client, secureKeys: _Keys()),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(kbQueueBridgeProvider);
    final runner = container.read(taskRunnerProvider);
    final taskId = await runner.enqueue(
      module: 'kb',
      taskType: KbVectorTaskService.taskType,
      payload: {'entryId': entryId, 'model': 'selected-embedding'},
    );
    expect((await runner.whenFinished(taskId)).status, QueueTaskStatus.failed);
    expect(client.calls, 1);
  });

  test('删除嵌入厂商后配置自动失效', () async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(embeddingConfigProvider, (_, _) {});
    final config = await container.read(embeddingConfigProvider.future);
    expect(config, isNotNull);
    await (db.delete(
      db.providers,
    )..where((t) => t.id.equals(config!.providerId))).go();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await container.read(embeddingConfigProvider.future), isNull);
    sub.close();
  });
}
