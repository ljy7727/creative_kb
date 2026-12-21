import 'dart:async';
import 'dart:convert';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:creative_kb/core/search/vector_index.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/features/kb/models/kb_ingest_models.dart';
import 'package:creative_kb/features/kb/models/kb_schema.dart';
import 'package:creative_kb/features/kb/services/kb_ai_gateway.dart';
import 'package:creative_kb/features/kb/services/kb_ai_gateway_impl.dart';
import 'package:creative_kb/features/kb/services/kb_embedding_config.dart';
import 'package:creative_kb/features/kb/services/kb_entry_service.dart';
import 'package:creative_kb/features/kb/services/kb_ingest_task.dart';
import 'package:creative_kb/features/kb/services/kb_vector_task.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'fake_gateway.dart';

class _DelayedEmbeddingGateway extends FakeKbAiGateway {
  _DelayedEmbeddingGateway() : super(const []);

  final started = Completer<void>();
  final response = Completer<List<double>>();

  @override
  Future<List<double>> embed({required String model, required String text}) {
    started.complete();
    return response.future;
  }
}

class _FailingEmbeddingGateway extends FakeKbAiGateway {
  _FailingEmbeddingGateway(super.responses);

  @override
  Future<List<double>> embed({
    required String model,
    required String text,
  }) async {
    throw StateError('模拟嵌入服务不可用');
  }
}

class _TestKeys extends SecureKeys {
  @override
  Future<String?> read(String keyRef) async => 'test-only-key';
}

class _EmbeddingClient implements LlmClient {
  int calls = 0;

  @override
  Future<List<List<double>>> embed({
    required ProviderConfig provider,
    required String model,
    required List<String> texts,
  }) async {
    calls++;
    return [
      [1, 0],
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late AppDatabase db;
  late KbEntryService entries;

  setUp(() {
    db = AppDatabase.inMemory();
    entries = KbEntryService(db);
  });
  tearDown(() => db.close());

  KbEntryInput input(
    String name, {
    String category = '设定/宗门',
    List<String> related = const [],
    String content = '护山大阵守护宗门。',
  }) => KbEntryInput(
    entryName: name,
    categoryPath: category,
    related: related,
    contentMd: content,
  );

  Future<void> seedVector(int id) => db.embeddingsDao.upsert(
    entryId: id,
    model: 'test-embed',
    dim: 2,
    vector: VectorCodec.encodeFloat32Le([1, 0]),
  );

  test('真实 SQLite：分类路径规范化后与分类树一致，关联名去空白与重复', () async {
    final report = await entries.createEntries([
      input('青云宗', category: ' / 设定 // 宗门 / ', related: [' 张小凡 ', '', '张小凡']),
      input('张小凡'),
    ]);
    final entry = (await db.kbEntriesDao.byId(report.entryIds.first))!;
    expect(entry.categoryPath, '设定/宗门');
    expect(await db.kbCategoriesDao.byPath(entry.categoryPath), isNotNull);
    expect(jsonDecode(entry.related), ['张小凡']);
    expect(report.pendingRelated, isEmpty);
    expect(await db.kbRelationsDao.forEntry(entry.id), hasLength(2));
  });

  test('真实 SQLite：同批重名拒绝入库且不留下分类、条目或 FTS', () async {
    await expectLater(
      entries.createEntries([input('青云宗'), input(' 青云宗 ')]),
      throwsFormatException,
    );
    expect(await db.kbEntriesDao.getAll(), isEmpty);
    expect(await db.kbCategoriesDao.getAll(), isEmpty);
    expect(await db.kbEntriesDao.searchFts('护山大阵'), isEmpty);
  });

  test('真实 SQLite：补建待创建目标、编辑与重命名均保留入向关联', () async {
    await entries.createEntries([
      input('青云宗', related: ['张小凡']),
    ]);
    final report = await entries.createEntries([input('张小凡')]);
    var target = (await db.kbEntriesDao.byId(report.entryIds.single))!;
    expect((await entries.relatedEntriesOf(target.id)).single.entryName, '青云宗');
    await entries.updateEntry(target.copyWith(summary: '普通编辑'), related: []);
    expect((await entries.relatedEntriesOf(target.id)).single.entryName, '青云宗');
    target = (await db.kbEntriesDao.byId(target.id))!;
    await entries.updateEntry(target.copyWith(entryName: '张师弟'), related: []);
    final source = (await db.kbEntriesDao.byName('青云宗'))!;
    expect(jsonDecode(source.related), ['张师弟']);
    expect(await entries.pendingRelatedNames(source), isEmpty);
    expect((await entries.relatedEntriesOf(source.id)).single.entryName, '张师弟');
    await entries.updateEntry(source, related: []);
    expect(await entries.relatedEntriesOf(target.id), isEmpty);
  });

  test('真实 SQLite：已存在名称不能再次入库，整个批次回滚', () async {
    await entries.createEntries([input('青云宗')]);
    await expectLater(
      entries.createEntries([
        input('新宗门', category: '新分类/分支', content: '回滚正文内容'),
        input('青云宗'),
      ]),
      throwsFormatException,
    );
    expect(await db.kbEntriesDao.getAll(), hasLength(1));
    expect(await db.kbCategoriesDao.byPath('新分类'), isNull);
    expect(await db.kbEntriesDao.searchFts('回滚正文'), isEmpty);
  });

  test('真实 SQLite：空白名称被服务拒绝，不能绕过向导校验', () async {
    await expectLater(
      entries.createEntries([input(' \n ')]),
      throwsFormatException,
    );
    expect(await db.kbEntriesDao.getAll(), isEmpty);
  });

  test('真实 SQLite：编辑名称或正文后 FTS 同步并清除过期向量', () async {
    final id = (await entries.createEntries([input('青云宗')])).entryIds.single;
    await seedVector(id);
    final row = (await db.kbEntriesDao.byId(id))!;
    await entries.updateEntry(
      row.copyWith(
        entryName: ' 碧水宗 ',
        categoryPath: ' / 设定 / 山门 / ',
        contentMd: '碧海潮生守护山门。',
      ),
      related: [],
    );
    final updated = (await db.kbEntriesDao.byId(id))!;
    expect(updated.entryName, '碧水宗');
    expect(updated.categoryPath, '设定/山门');
    expect(await db.kbEntriesDao.searchFts('护山大阵'), isEmpty);
    expect((await db.kbEntriesDao.searchFts('碧海潮生')).single.entry.id, id);
    expect(await db.embeddingsDao.byEntry(id), isNull);
  });

  test('真实 SQLite：仅编辑关联或分类保留仍然有效的向量', () async {
    final id = (await entries.createEntries([input('青云宗')])).entryIds.single;
    await seedVector(id);
    await entries.updateEntry(
      (await db.kbEntriesDao.byId(id))!.copyWith(categoryPath: '设定/正道'),
      related: ['未创建的条目'],
    );
    expect(await db.embeddingsDao.byEntry(id), isNotNull);
  });

  test('真实 SQLite：编辑为已有名称失败，旧关联、向量与 FTS 均保留', () async {
    final report = await entries.createEntries([
      input('青云宗', related: ['张小凡']),
      input('张小凡'),
    ]);
    final id = report.entryIds.first;
    await seedVector(id);
    await expectLater(
      entries.updateEntry(
        (await db.kbEntriesDao.byId(id))!.copyWith(entryName: '张小凡'),
        related: [],
      ),
      throwsFormatException,
    );
    expect((await db.kbEntriesDao.byId(id))!.entryName, '青云宗');
    expect(await db.kbRelationsDao.forEntry(id), hasLength(2));
    expect(await db.embeddingsDao.byEntry(id), isNotNull);
    expect(await db.kbEntriesDao.searchFts('青云宗'), hasLength(1));
  });

  test('真实 SQLite：已删除条目不能经编辑重新留下孤立关联', () async {
    final report = await entries.createEntries([input('青云宗'), input('张小凡')]);
    final row = (await db.kbEntriesDao.byId(report.entryIds.first))!;
    await entries.deleteEntry(row.id);
    await expectLater(
      entries.updateEntry(row, related: ['张小凡']),
      throwsStateError,
    );
    expect(await db.kbRelationsDao.forEntry(row.id), isEmpty);
  });

  test('真实 SQLite：其他模块任务占据队首也能处理向量任务，limit 只作用于本模块', () async {
    final id = (await entries.createEntries([input('青云宗')])).entryIds.single;
    final otherId = await db.taskQueueDao.add(
      TaskQueueCompanion.insert(
        module: 'books',
        taskType: 'import',
        payload: '{}',
      ),
    );
    final vectors = KbVectorTaskService(db, gateway: FakeKbAiGateway(const []));
    await vectors.enqueue(entryId: id, model: 'test-embed');
    expect(await vectors.processPending(limit: 1), (
      success: 1,
      failed: 0,
      skipped: 0,
    ));
    expect(
      (await db.taskQueueDao.byId(otherId))!.status,
      QueueTaskStatus.pending,
    );
    expect(await vectors.isVectorized(id), isTrue);
  });

  for (final vector in <List<double>>[
    [],
    [double.nan],
    [double.infinity],
  ]) {
    test('真实 SQLite：非法向量 $vector 失败不影响条目、关联与 FTS', () async {
      final report = await entries.createEntries([
        input('青云宗', related: ['张小凡']),
        input('张小凡'),
      ]);
      final id = report.entryIds.first;
      final vectors = KbVectorTaskService(
        db,
        gateway: FakeKbAiGateway(const [], embedVector: vector),
      );
      final taskId = await vectors.enqueue(entryId: id, model: 'test-embed');
      expect(await vectors.processPending(), (
        success: 0,
        failed: 1,
        skipped: 0,
      ));
      expect(
        (await db.taskQueueDao.byId(taskId))!.status,
        QueueTaskStatus.failed,
      );
      expect(await vectors.isVectorized(id), isFalse);
      expect(await db.kbEntriesDao.byId(id), isNotNull);
      expect(await db.kbRelationsDao.forEntry(id), hasLength(2));
      expect(await db.kbEntriesDao.searchFts('护山大阵'), hasLength(2));
    });
  }

  test('真实 SQLite：向量请求期间编辑正文，旧响应不能覆盖新内容的向量状态', () async {
    final id = (await entries.createEntries([input('青云宗')])).entryIds.single;
    final gateway = _DelayedEmbeddingGateway();
    final vectors = KbVectorTaskService(db, gateway: gateway);
    final taskId = await vectors.enqueue(entryId: id, model: 'test-embed');
    final processing = vectors.processPending();
    await gateway.started.future;
    await entries.updateEntry(
      (await db.kbEntriesDao.byId(id))!.copyWith(contentMd: '全新的宗门正文'),
      related: [],
    );
    gateway.response.complete([1, 0]);
    expect(await processing, (success: 0, failed: 1, skipped: 0));
    expect(
      (await db.taskQueueDao.byId(taskId))!.status,
      QueueTaskStatus.failed,
    );
    expect(await db.embeddingsDao.byEntry(id), isNull);
    expect(await db.kbEntriesDao.searchFts('全新的宗门'), hasLength(1));
  });

  test('真实 SQLite：向量请求期间删除条目，不能写入孤立向量', () async {
    final id = (await entries.createEntries([input('青云宗')])).entryIds.single;
    final gateway = _DelayedEmbeddingGateway();
    final vectors = KbVectorTaskService(db, gateway: gateway);
    await vectors.enqueue(entryId: id, model: 'test-embed');
    final processing = vectors.processPending();
    await gateway.started.future;
    await entries.deleteEntry(id);
    gateway.response.complete([1, 0]);
    expect(await processing, (success: 0, failed: 1, skipped: 0));
    expect(await db.embeddingsDao.byEntry(id), isNull);
    expect(await db.kbEntriesDao.searchFts('护山大阵'), isEmpty);
  });

  test('真实 SQLite：清洗→Schema 校验→批量入库→向量服务失败仍可检索与删除', () async {
    const schema = KbSchema(
      id: 'sect',
      name: '宗门势力',
      fields: [KbSchemaField(key: 'location', label: '驻地', required: true)],
    );
    final gateway = _FailingEmbeddingGateway([
      jsonEncode({
        'cleaned': '青云宗位于青云山脉，山门由护山大阵守护。',
        'proposedCategory': '仙侠设定/势力宗门',
        'proposedSchemaId': 'sect',
        'entries': [
          {
            'entryName': '青云宗',
            'summary': '青云山脉的宗门',
            'contentMd': '## 山门\n护山大阵守护宗门。',
            'relatedEntries': ['龙首峰', '待创建山峰'],
            'location': '青云山脉',
          },
          {'entryName': '龙首峰', 'location': '青云山脉'},
        ],
      }),
    ]);
    final outcome =
        await KbIngestTask(
          db,
          gateway: gateway,
          loadSchemas: () async => [schema],
        ).run(
          rawText: '青云宗位于青云山脉，辖龙首峰，山门由护山大阵守护。',
          intensity: const IntensityParams(code: 'standard'),
        );
    expect(outcome.error, isNull);
    final result = outcome.result!;
    expect(result.proposedSchemaId, schema.id);
    for (final entry in result.entries) {
      expect(schema.validateExtra(entry.extra), isEmpty);
    }
    final report = await entries.createEntries([
      for (final entry in result.entries)
        KbEntryInput(
          entryName: entry.entryName,
          categoryPath: result.proposedCategory,
          summary: entry.summary,
          contentMd: entry.contentMd,
          related: entry.related,
          extra: entry.extra,
          source: 'ai',
        ),
    ]);
    final id = report.entryIds.first;
    expect(report.pendingRelated, ['青云宗 → 待创建山峰']);
    final saved = (await db.kbEntriesDao.byId(id))!;
    expect(jsonDecode(saved.extra), {'location': '青云山脉'});
    expect(await entries.relatedEntriesOf(id), hasLength(1));
    final vectors = KbVectorTaskService(db, gateway: gateway);
    for (final entryId in report.entryIds) {
      await vectors.enqueue(entryId: entryId, model: 'test-embed');
    }
    expect(await vectors.processPending(), (success: 0, failed: 2, skipped: 0));
    expect(await vectors.isVectorized(id), isFalse);
    expect(await db.kbEntriesDao.searchFts('宗门 护山大阵'), isNotEmpty);
    expect(await db.kbRelationsDao.forEntry(id), hasLength(2));
    expect(await db.usageLogDao.recent(), hasLength(1));
    await entries.deleteEntry(id);
    expect(await db.kbEntriesDao.byId(id), isNull);
    expect(await db.kbRelationsDao.forEntry(report.entryIds.last), isEmpty);
    expect(await db.kbEntriesDao.searchFts('护山大阵'), isEmpty);
  });

  test('真实 SQLite：未配置向量网关时保留待处理任务和已经入库的条目', () async {
    final id = (await entries.createEntries([input('青云宗')])).entryIds.single;
    final vectors = KbVectorTaskService(db);
    final taskId = await vectors.enqueue(entryId: id, model: 'test-embed');
    expect(await vectors.processPending(), (success: 0, failed: 0, skipped: 1));
    expect(
      (await db.taskQueueDao.byId(taskId))!.status,
      QueueTaskStatus.pending,
    );
    expect(await db.kbEntriesDao.byId(id), isNotNull);
    expect(await vectors.isVectorized(id), isFalse);
  });

  test('真实 SQLite：嵌入配置改变后旧任务不能把新模型向量标成旧模型', () async {
    final providerId = await db.providersDao.add(
      ProvidersCompanion.insert(
        name: 'test-provider',
        baseUrl: 'https://example.invalid/v1',
        presetCode: 'custom',
        keyRef: const Value('test-key-ref'),
      ),
    );
    await KbEmbeddingConfigResolver.save(
      db,
      providerId: providerId,
      model: 'new-model',
    );
    final client = _EmbeddingClient();
    final gateway = LlmClientKbAiGateway(
      db,
      client: client,
      secureKeys: _TestKeys(),
    );
    await expectLater(
      gateway.embed(model: 'old-model', text: '正文'),
      throwsA(
        isA<KbAiNotConfiguredException>().having(
          (error) => error.toString(),
          'message',
          contains('已变更'),
        ),
      ),
    );
    expect(client.calls, 0);
  });

  test('入库解析拒绝空白正文、空白名称和错误基础字段类型', () {
    for (final body in [
      {
        'cleaned': ' \n ',
        'entries': [
          {'entryName': 'A'},
        ],
      },
      {
        'cleaned': '正文',
        'entries': [
          {'entryName': ' \n '},
        ],
      },
      {
        'cleaned': '正文',
        'entries': [
          {'entryName': 42},
        ],
      },
      {
        'cleaned': '正文',
        'entries': [
          {'entryName': 'A', 'tags': '宗门'},
        ],
      },
    ]) {
      expect(
        () => KbIngestParser.parse(jsonEncode(body)),
        throwsA(isA<KbIngestValidationException>()),
      );
    }
  });

  test('Schema 数字字段拒绝 NaN 和无穷值', () {
    const schema = KbSchema(
      id: 'test',
      name: 'test',
      fields: [
        KbSchemaField(
          key: 'count',
          label: '数量',
          type: KbSchemaFieldType.number,
        ),
      ],
    );
    for (final value in [double.nan, double.infinity, 'NaN', 'Infinity']) {
      expect(schema.validateExtra({'count': value}), isNotEmpty);
    }
  });

  test('真实 SQLite：网关首次异常的 attempts 反映实际调用数', () async {
    final gateway = FakeKbAiGateway(const []);
    final result =
        await KbIngestTask(
          db,
          gateway: gateway,
          loadSchemas: () async => [KbSchema.fallbackGeneral()],
        ).run(
          rawText: '正文',
          intensity: const IntensityParams(code: 'standard'),
        );
    expect(gateway.completeCalls, 1);
    expect(result.attempts, 1);
    expect(
      await db.taskQueueDao.byStatus(QueueTaskStatus.failed),
      hasLength(1),
    );
  });
}
