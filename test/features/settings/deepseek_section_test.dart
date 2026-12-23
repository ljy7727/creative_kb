// DeepSeek 设置：填 Key 自动连接、选模型、改自定义思考强度。
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/model_availability.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:creative_kb/core/seed/intensity_seed.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:creative_kb/features/settings/widgets/deepseek_section.dart';
import 'package:creative_kb/features/settings/widgets/intensity_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore implements KeyStore {
  final values = <String, String>{};

  @override
  Future<bool> containsKey(String key) async => values.containsKey(key);

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async =>
      value == null ? values.remove(key) : values[key] = value;
}

class _Client extends Fake implements LlmClient {
  Object? error;

  @override
  Future<List<ModelInfo>> listModels(ProviderConfig provider) async {
    if (error case final error?) throw error;
    return [
      for (final id in ['deepseek-flash', 'deepseek-v4-pro'])
        ModelInfo(id: id, tags: const []),
    ];
  }
}

void main() {
  late AppDatabase db;
  late _MemoryStore store;
  late _Client client;

  setUp(() {
    db = AppDatabase.inMemory();
    store = _MemoryStore();
    client = _Client();
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          secureKeysProvider.overrideWithValue(SecureKeys(store: store)),
          llmClientProvider.overrideWithValue(client),
        ],
        child: MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  Future<String> activeModel() async =>
      (await ChatModelAvailability(db).get()).single.model.modelId;

  testWidgets('填 Key 后自动获取模型，默认 flash，可改选 pro', (tester) async {
    await pump(tester, const DeepSeekSection());
    await tester.enterText(find.byType(TextField), ' sk-test ');
    await tester.tap(find.text('保存并连接'));
    await tester.pumpAndSettle();

    expect(store.values.values, ['sk-test']);
    expect(await activeModel(), 'deepseek-flash');

    await tester.tap(find.text('deepseek-v4-pro'));
    await tester.pumpAndSettle();
    expect(await activeModel(), 'deepseek-v4-pro');

    // 刷新列表不改变已选的模型。
    await tester.tap(find.text('刷新模型列表'));
    await tester.pumpAndSettle();
    expect(await activeModel(), 'deepseek-v4-pro');
    await unmount(tester);
  });

  testWidgets('连接失败时 Key 仍保存并说明原因，不会重复建厂商', (tester) async {
    client.error = LlmAuthException('Key 无效');
    await pump(tester, const DeepSeekSection());
    for (final key in ['sk-bad', 'sk-good']) {
      await tester.enterText(find.byType(TextField), key);
      await tester.tap(find.text('保存并连接'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (key == 'sk-bad') {
        expect(find.textContaining('没连上 DeepSeek'), findsOneWidget);
      }
      client.error = null;
      await tester.pumpAndSettle();
    }
    expect(await db.providersDao.getAll(), hasLength(1));
    expect(store.values.values, ['sk-good']);
    expect(await activeModel(), 'deepseek-flash');
    await unmount(tester);
  });

  testWidgets('自定义档可选思考强度并保存', (tester) async {
    for (final (:code, :name, :paramsJson) in IntensitySeed.all()) {
      await db.intensityPresetsDao.insertIfAbsent(
        code: code,
        name: name,
        paramsJson: paramsJson,
      );
    }
    await pump(tester, const IntensitySection());
    await tester.tap(find.text('修改参数'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('最高').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(
      (await db.intensityPresetsDao.byCode('custom'))!.params,
      contains('"reasoning_effort":"max"'),
    );
    await unmount(tester);
  });
}
