import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../../core/db/database.dart';
import '../../../core/llm/llm_client.dart';
import '../../../core/llm/model_availability.dart';
import '../../../core/llm/providers.dart';
import '../../../core/storage/secure_keys.dart';
import '../../../core/tasks/cost_estimator.dart';
import '../../../core/tasks/usage_ledger.dart';
import 'kb_ai_gateway.dart';
import 'kb_embedding_config.dart';

/// 从库内挑选一个可用于结构化任务的模型（docs/02 A3 推荐策略：
/// 结构化/深度任务 reasoning 优先，其次 general，再取第一个）。
/// 仅考虑配置了 Key 且有启用模型的厂商；无可用项返回 null。
Future<({ProviderRow provider, ModelRow model})?> pickKbChatModel(
  AppDatabase db,
) async {
  final candidates = await ChatModelAvailability(db).get();
  if (candidates.isEmpty) return null;
  int rank(ModelRow model) {
    final tags = decodeTags(model.tags);
    if (tags.contains('reasoning')) return 0;
    if (tags.contains('general')) return 1;
    return 2;
  }

  candidates.sort((a, b) => rank(a.model).compareTo(rank(b.model)));
  return candidates.first;
}

/// 任一厂商「有 Key 且有启用对话模型」即视为 AI 可用。
Future<bool> hasUsableChatModel(AppDatabase db) async {
  return (await ChatModelAvailability(db).get()).isNotEmpty;
}

List<String> decodeTags(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) return [for (final tag in decoded) '$tag'];
  } catch (_) {
    // tags 损坏按空处理。
  }
  return const [];
}

/// 生产实现：core/llm 的 OpenAiCompatLlmClient + SecureKeys 读 Key
/// （docs/00 D2：密文不落库，运行时解出后组装 ProviderConfig）。
class LlmClientKbAiGateway implements KbAiGateway {
  LlmClientKbAiGateway(this._db, {LlmClient? client, SecureKeys? secureKeys})
    : _client = client ?? OpenAiCompatLlmClient(),
      _secureKeys = secureKeys ?? SecureKeys();

  final AppDatabase _db;
  final LlmClient _client;
  final SecureKeys _secureKeys;

  @override
  Future<KbAiCompletion> complete({
    required String system,
    required String user,
    double? temperature,
    int? maxTokens,
  }) async {
    final picked = await pickKbChatModel(_db);
    if (picked == null) {
      throw const KbAiNotConfiguredException('未配置可用模型，请先到设置添加厂商并拉取模型');
    }
    final apiKey = await _secureKeys.read(picked.provider.keyRef!);
    if (apiKey == null || apiKey.isEmpty) {
      throw KbAiNotConfiguredException(
        '未找到厂商「${picked.provider.name}」的 API Key，请到设置中重新保存',
      );
    }
    final result = await _client.chat(
      provider: ProviderConfig(
        name: picked.provider.name,
        baseUrl: picked.provider.baseUrl,
        apiKey: apiKey,
      ),
      model: picked.model.modelId,
      messages: [ChatMessage.system(system), ChatMessage.user(user)],
      temperature: temperature,
      maxTokens: maxTokens,
    );
    return KbAiCompletion(
      text: result.content,
      model: picked.model.modelId,
      providerName: picked.provider.name,
      inputTokens: result.usage.inputTokens,
      outputTokens: result.usage.outputTokens,
    );
  }

  @override
  Future<List<double>> embed({
    required String model,
    required String text,
  }) async {
    // 队列可能保留旧模型任务，配置切换后拒绝执行，防止向量模型标签错配。
    final config = await KbEmbeddingConfigResolver.resolve(_db);
    if (config == null) {
      throw const KbAiNotConfiguredException('未配置嵌入模型，无法向量化');
    }
    if (model != config.model) {
      throw const KbAiNotConfiguredException('嵌入模型配置已变更，请按当前配置重新向量化');
    }
    final provider = await _db.providersDao.byId(config.providerId);
    if (provider == null || (provider.keyRef ?? '').isEmpty) {
      throw const KbAiNotConfiguredException('嵌入模型厂商不存在或未配置 Key');
    }
    final quota = await UsageLedger(_db).dailyUsage();
    if (quota.exceeded) {
      await _recordEmbeddingUsage(
        providerName: provider.name,
        model: config.model,
        status: UsageStatus.blocked,
        usage: const UsageInfo(inputTokens: 0, outputTokens: 0),
        durationMs: 0,
        error: quota.blockedMessage(),
      );
      throw KbQuotaExceededException(quota.blockedMessage());
    }
    final watch = Stopwatch()..start();
    var usage = const UsageInfo(inputTokens: 0, outputTokens: 0);
    late final List<List<double>> vectors;
    try {
      final apiKey = await _secureKeys.read(provider.keyRef!);
      if (apiKey == null || apiKey.isEmpty) {
        throw const KbAiNotConfiguredException('未找到嵌入厂商的 API Key，请到设置中重新保存');
      }
      final requestProvider = ProviderConfig(
        name: provider.name,
        baseUrl: provider.baseUrl,
        apiKey: apiKey,
      );
      // max_tokens 仅封顶聊天输出，嵌入接口不支持，不能透传单次上限。
      usage = estimateEmbeddingUsage([text]);
      final client = _client;
      if (client is EmbeddingUsageClient) {
        final result = await (client as EmbeddingUsageClient).embedWithUsage(
          provider: requestProvider,
          model: config.model,
          texts: [text],
        );
        vectors = result.vectors;
        usage = result.usage;
      } else {
        vectors = await client.embed(
          provider: requestProvider,
          model: config.model,
          texts: [text],
        );
      }
      if (vectors.length != 1 ||
          vectors.first.isEmpty ||
          vectors.first.any((value) => !value.isFinite)) {
        throw LlmServerException('嵌入接口返回无效向量');
      }
    } catch (error) {
      await _recordEmbeddingUsage(
        providerName: provider.name,
        model: config.model,
        status: UsageStatus.error,
        usage: usage,
        durationMs: watch.elapsedMilliseconds,
        // 厂商异常可能含输入或 Key，既不持久化也不继续向队列传播原文。
        error: '嵌入请求失败；未返回用量时按输入字符数估算',
      );
      const message = '嵌入请求失败，请检查厂商配置或稍后重试';
      // 保留类型化错误供调用方处理，但不携带厂商原文或 cause。
      throw switch (error) {
        KbAiNotConfiguredException() => const KbAiNotConfiguredException(
          '未找到嵌入厂商的 API Key，请到设置中重新保存',
        ),
        LlmAuthException() => LlmAuthException(
          message,
          statusCode: error.statusCode,
        ),
        LlmRateLimitException() => LlmRateLimitException(
          message,
          statusCode: error.statusCode,
        ),
        LlmServerException() => LlmServerException(
          message,
          statusCode: error.statusCode,
        ),
        LlmBadRequestException() => LlmBadRequestException(
          message,
          statusCode: error.statusCode,
        ),
        LlmNetworkException() => LlmNetworkException(message),
        LlmCancelledException() => LlmCancelledException(message),
        _ => LlmException(message),
      };
    }
    await _recordEmbeddingUsage(
      providerName: provider.name,
      model: config.model,
      status: UsageStatus.ok,
      usage: usage,
      durationMs: watch.elapsedMilliseconds,
    );
    return vectors.first;
  }

  Future<void> _recordEmbeddingUsage({
    required String providerName,
    required String model,
    required UsageStatus status,
    required UsageInfo usage,
    required int durationMs,
    String? error,
  }) async {
    await _db.usageLogDao.add(
      UsageLogsCompanion.insert(
        module: 'kb',
        taskType: 'kb_embed',
        providerName: providerName,
        model: model,
        inputTokens: Value(usage.inputTokens),
        outputTokens: Value(usage.outputTokens),
        durationMs: Value(durationMs),
        costEstimate: Value(
          await CostEstimator(_db).estimate(
            modelId: model,
            inputTokens: usage.inputTokens,
            outputTokens: usage.outputTokens,
          ),
        ),
        status: status,
        error: Value(error),
      ),
    );
  }
}
