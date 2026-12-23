import 'dart:async';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/model_availability.dart';
import 'package:creative_kb/core/llm/model_catalog.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/features/fragments/services/fragment_ai_invoker.dart';
import 'package:creative_kb/features/kb/providers/kb_providers.dart';
import 'package:creative_kb/features/kb/services/kb_ai_gateway_impl.dart';
import 'package:creative_kb/features/prompts/providers/prompts_providers.dart';
import 'package:creative_kb/features/prompts/services/prompt_ai_contracts.dart';
import 'package:creative_kb/features/prompts/services/prompt_ai_invoker_impl.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client implements LlmClient {
  List<String> modelIds = [];
  final chatModels = <String>[];

  @override
  Future<List<ModelInfo>> listModels(ProviderConfig provider) async => [
    for (final id in modelIds) ModelInfo(id: id),
  ];

  @override
  Future<ChatResult> chat({
    required ProviderConfig provider,
    required String model,
    required List<ChatMessage> messages,
    double? temperature,
    double? topP,
    int? maxTokens,
    Map<String, dynamic>? extra,
    void Function(String delta)? onDelta,
  }) async {
    chatModels.add(model);
    return const ChatResult(
      content: '{}',
      usage: UsageInfo(inputTokens: 1, outputTokens: 1),
    );
  }

  @override
  Future<List<List<double>>> embed({
    required ProviderConfig provider,
    required String model,
    required List<String> texts,
  }) async => throw StateError('Chat actions must not call embeddings');
}

class _Keys extends SecureKeys {
  @override
  Future<String?> read(String keyRef) async => 'test-only-key';
}

/// Subscribe before changing settings, as mounted pages do. No invalidation,
/// container recreation or navigation is used to make the assertions pass.
Future<void> _expectReady(
  ProviderContainer container,
  bool ready, {
  String? modelId,
  String? providerName,
}) async {
  final done = Completer<void>();
  void check() {
    final fragment = container.read(optimizeAiContextProvider);
    final prompt = container.read(promptAiReadyProvider);
    final kb = container.read(kbAiAvailableProvider);
    if (!fragment.hasValue || !prompt.hasValue || !kb.hasValue) return;
    if ((fragment.value != null) == ready &&
        prompt.value == ready &&
        kb.value == ready &&
        (modelId == null || fragment.value?.modelId == modelId) &&
        (providerName == null ||
            fragment.value?.providerName == providerName)) {
      if (!done.isCompleted) done.complete();
    }
  }

  final fragmentSub = container.listen(optimizeAiContextProvider, (_, _) {
    check();
  });
  final promptSub = container.listen(promptAiReadyProvider, (_, _) {
    check();
  });
  final kbSub = container.listen(kbAiAvailableProvider, (_, _) {
    check();
  });
  try {
    check();
    await done.future.timeout(const Duration(seconds: 5));
  } finally {
    fragmentSub.close();
    promptSub.close();
    kbSub.close();
  }
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.inMemory();
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    container.listen(optimizeAiContextProvider, (_, _) {});
    container.listen(promptAiReadyProvider, (_, _) {});
    container.listen(kbAiAvailableProvider, (_, _) {});
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<int> addProvider({String? keyRef = 'key'}) => db.providersDao.add(
    ProvidersCompanion.insert(
      name: 'Test',
      baseUrl: 'https://example.invalid/v1',
      presetCode: 'deepseek',
      keyRef: Value(keyRef),
    ),
  );

  Future<int> addModel(int providerId, String id) => db.modelsDao.upsertModelId(
    providerId: providerId,
    modelId: id,
    displayName: id,
  );

  test(
    'all three mounted providers react to key, activation and tag changes',
    () async {
      await _expectReady(container, false);
      final providerId = await addProvider(keyRef: null);
      final modelId = await addModel(providerId, 'chat-one');
      await _expectReady(container, false);

      final provider = (await db.providersDao.byId(providerId))!;
      await db.providersDao.updateRow(
        provider.copyWith(keyRef: const Value('key')),
      );
      await _expectReady(container, true, modelId: 'chat-one');

      await db.modelsDao.setActive(modelId, false);
      await _expectReady(container, false);
      await db.modelsDao.setActive(modelId, true);
      await _expectReady(container, true);
      await db.modelsDao.updateTags(modelId, '["embedding"]');
      await _expectReady(container, false);
      await db.modelsDao.updateTags(modelId, '["general"]');
      await _expectReady(container, true);
      await db.modelsDao.updateTags(modelId, '["embedding"]');
      await _expectReady(container, false);

      await addModel(providerId, 'chat-two');
      await _expectReady(container, true, modelId: 'chat-two');
      await db.providersDao.updateRow(
        provider.copyWith(name: 'Renamed', keyRef: const Value('key')),
      );
      await _expectReady(container, true, providerName: 'Renamed');
      await db.providersDao.updateRow(
        provider.copyWith(keyRef: const Value(' ')),
      );
      await _expectReady(container, false);
      await db.providersDao.updateRow(
        provider.copyWith(keyRef: const Value('key')),
      );
      await _expectReady(container, true);
      await db.modelsDao.removeByProvider(providerId);
      await _expectReady(container, false);
      await addModel(providerId, 'chat-three');
      await _expectReady(container, true, modelId: 'chat-three');
      await db.providersDao.remove(providerId);
      await _expectReady(container, false);
    },
  );

  test(
    'catalog refresh reacts without ever enabling embedding-only models',
    () async {
      await _expectReady(container, false);
      final providerId = await addProvider();
      final client = _Client()..modelIds = ['text-embedding-v3'];
      const config = ProviderConfig(
        name: 'Test',
        baseUrl: 'https://example.invalid/v1',
        apiKey: 'test-only-key',
      );
      final catalog = ModelCatalog(client, db);
      final states = <bool>[];
      final sub = container.listen(promptAiReadyProvider, (_, next) {
        if (next.hasValue) states.add(next.value!);
      });
      try {
        await catalog.refresh(provider: config, providerId: providerId);
        await _expectReady(container, false);
        expect(await hasUsableChatModel(db), isFalse);
        expect(await pickOptimizeModel(db), isNull);
        expect(await pickKbChatModel(db), isNull);

        client.modelIds = ['text-embedding-v3', 'chat-fetched'];
        await catalog.refresh(provider: config, providerId: providerId);
        await _expectReady(container, true, modelId: 'chat-fetched');
        expect(states.where((state) => state).length, 1);
        final fetched = (await db.modelsDao.byProviderAndModelId(
          providerId,
          'chat-fetched',
        ))!;
        await catalog.setTags(fetched.id, ['embedding']);
        await _expectReady(container, false);
        await catalog.setTags(fetched.id, ['vision']);
        await _expectReady(container, true);
      } finally {
        sub.close();
      }
    },
  );

  test(
    'actual selectors share eligibility and preserve KB reasoning priority',
    () async {
      final missingKey = await addProvider(keyRef: null);
      await addModel(missingKey, 'unconfigured-chat');
      final providerId = await addProvider();
      await addModel(providerId, 'text-embedding-v3');
      final tagged = await addModel(providerId, 'custom-vector');
      await db.modelsDao.updateTags(tagged, '["embedding","long_context"]');
      final inactive = await addModel(providerId, 'inactive-chat');
      await db.modelsDao.setActive(inactive, false);
      final general = await addModel(providerId, 'chat-general');
      await db.modelsDao.updateTags(general, '["general"]');
      final reasoning = await addModel(providerId, 'chat-reasoning');
      await db.modelsDao.updateTags(reasoning, '["reasoning"]');

      expect((await pickOptimizeModel(db))!.model.modelId, 'chat-general');
      expect((await pickKbChatModel(db))!.model.modelId, 'chat-reasoning');
      final client = _Client();
      final prompt = LlmPromptAiInvoker(
        db,
        client: client,
        secureKeys: _Keys(),
      );
      final kb = LlmClientKbAiGateway(db, client: client, secureKeys: _Keys());
      await prompt.invoke(
        operation: PromptAiOperation.generate,
        systemPrompt: 'Test',
        userPrompt: 'Test',
        intensityCode: 'standard',
      );
      await kb.complete(system: 'Test', user: 'Test');
      expect(client.chatModels, ['chat-general', 'chat-reasoning']);

      await db.modelsDao.setActive(general, false);
      await db.modelsDao.setActive(reasoning, false);
      await _expectReady(container, false);
      expect(await pickOptimizeModel(db), isNull);
      expect(await pickKbChatModel(db), isNull);
      await expectLater(
        prompt.invoke(
          operation: PromptAiOperation.generate,
          systemPrompt: 'Test',
          userPrompt: 'Test',
          intensityCode: 'standard',
        ),
        throwsA(isA<PromptAiException>()),
      );
      await expectLater(
        kb.complete(system: 'Test', user: 'Test'),
        throwsA(isA<KbAiNotConfiguredException>()),
      );
      expect(client.chatModels, hasLength(2));
    },
  );

  test('其他厂商的旧配置不再参与 AI 调用', () async {
    final id = await db.providersDao.add(
      ProvidersCompanion.insert(
        name: '旧厂商',
        baseUrl: 'https://example.invalid/v1',
        presetCode: 'custom',
        keyRef: const Value('key'),
      ),
    );
    await addModel(id, 'old-chat');
    expect(await ChatModelAvailability(db).get(), isEmpty);
  });

  test(
    'untagged legacy models use heuristic; explicit tags stay authoritative',
    () async {
      final providerId = await addProvider();
      final embeddingId = await addModel(providerId, 'text-embedding-v3');
      final embedding = (await db.modelsDao.byProvider(providerId)).single;
      expect(isChatModel(embedding), isFalse);
      expect(isChatModel(embedding.copyWith(tags: '{broken')), isFalse);
      expect(isChatModel(embedding.copyWith(tags: '["general"]')), isTrue);
      expect(
        isChatModel(embedding.copyWith(tags: '["general"]', isActive: false)),
        isFalse,
      );
      await db.modelsDao.updateTags(embeddingId, '{broken');
      expect(await hasUsableChatModel(db), isFalse);
      await addModel(providerId, 'unknown-chat');
      expect(
        (await ChatModelAvailability(db).get()).single.model.modelId,
        'unknown-chat',
      );
    },
  );
}
