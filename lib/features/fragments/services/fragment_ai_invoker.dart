// 灵感优化 AI 调用缝 + 生产绑定（core/llm StructuredOutput，docs/01 第五节）。
// FragmentAiInvoker 是本模块与 LLM 层的唯一边界：测试注入脚本化假实现，
// 生产默认实现 StructuredOutputInvoker 走 StructuredOutput.request（围栏剥离、
// Schema 校验、失败重试 ≤2 均由其内部完成）。
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/llm/intensity.dart';
import '../../../core/llm/llm_client.dart';
import '../../../core/llm/model_availability.dart';
import '../../../core/llm/providers.dart';
import '../../../core/llm/structured_output.dart';
import '../../../core/storage/secure_keys.dart';
import '../../../core/tasks/task_runner.dart' show TaskCancelledException;
import '../models/fragment_models.dart';

/// 一次灵感优化 AI 调用的输入。
class FragmentAiRequest {
  const FragmentAiRequest({
    required this.systemPrompt,
    required this.userPrompt,
    required this.providerName,
    required this.baseUrl,
    required this.keyRef,
    required this.modelId,
    required this.params,
    this.onActivity,
  });

  final String systemPrompt;
  final String userPrompt;

  /// 目标厂商信息：实现方据此组装 chat 请求（Key 按 keyRef 从安全存储读取）。
  final String providerName;
  final String baseUrl;
  final String keyRef;
  final String modelId;

  /// 强度参数（docs/02 A4），maxTokens 已按单次上限封顶。
  final IntensityParams params;

  /// 收到流式片段时回调；抛 [TaskCancelledException] 即断开请求。
  final void Function()? onActivity;
}

/// AI 调用回复：模型原始输出（应仅含 JSON）+ usage。
class FragmentAiReply {
  const FragmentAiReply({
    required this.content,
    this.inputTokens = 0,
    this.outputTokens = 0,
  });

  final String content;
  final int inputTokens;
  final int outputTokens;
}

abstract interface class FragmentAiInvoker {
  Future<FragmentAiReply> invoke(FragmentAiRequest request);
}

/// 供「AI 是否可用」提示用的统一文案（docs/00 验收2、docs/01 第四节）。
const aiNotConfiguredMessage = '先到「设置 → 模型厂商」填写 API Key 并启用一个模型';

/// docs/02 B2 输出契约对应的 Schema（与 parseOptimizeOutput 同一约定）。
const fragmentContractSchema = StructSchema.object(
  properties: {
    'items': StructSchema.array(
      items: StructSchema.object(
        properties: {
          'title': StructSchema.string(),
          'content': StructSchema.string(),
          'tags': StructSchema.array(items: StructSchema.string()),
          'context': StructSchema.string(),
        },
        required: {'title', 'content'},
      ),
    ),
  },
  required: {'items'},
);

/// 生产实现：core/llm StructuredOutput+ SecureKeys 读 Key（docs/00 D2）。
class StructuredOutputInvoker implements FragmentAiInvoker {
  StructuredOutputInvoker({LlmClient? client, SecureKeys? secureKeys})
    : _client = client ?? OpenAiCompatLlmClient(),
      _secureKeys = secureKeys ?? SecureKeys();

  final LlmClient _client;
  final SecureKeys _secureKeys;

  @override
  Future<FragmentAiReply> invoke(FragmentAiRequest request) async {
    final apiKey = await _secureKeys.read(request.keyRef);
    if (apiKey == null || apiKey.isEmpty) {
      throw FragmentOptimizeException(
        '未找到厂商「${request.providerName}」的 API Key，请到设置中重新保存',
      );
    }

    var inputTokens = 0;
    var outputTokens = 0;
    var receivedTokens = 0;
    final structured = StructuredOutput(client: _client);
    final StructuredResult<Map<String, dynamic>> result;
    try {
      result = await structured.request<Map<String, dynamic>>(
        provider: ProviderConfig(
          name: request.providerName,
          baseUrl: request.baseUrl,
          apiKey: apiKey,
        ),
        model: request.modelId,
        messages: [
          ChatMessage.system(request.systemPrompt),
          ChatMessage.user(request.userPrompt),
        ],
        schema: fragmentContractSchema,
        // 业务校验一并放进内层重试，避免与任务层重试相乘（最多 3×3 次）。
        decode: (json) {
          parseOptimizeOutput(jsonEncode(json));
          return json;
        },
        onUsage: (usage) {
          inputTokens += usage.inputTokens;
          outputTokens += usage.outputTokens;
          receivedTokens = 0;
        },
        onDelta: (delta) => receivedTokens += estimateTokens(delta),
        onActivity: request.onActivity,
        intensity: request.params,
      );
    } on TaskCancelledException {
      // 断开前已生成的部分厂商照常计费，按估算值上报。
      throw FragmentOptimizeException(
        '任务已取消',
        inputTokens:
            inputTokens +
            estimateTokens(request.systemPrompt) +
            estimateTokens(request.userPrompt),
        outputTokens: outputTokens + receivedTokens,
      );
    } on LlmException catch (error) {
      throw FragmentOptimizeException(
        'AI 调用失败：$error',
        inputTokens: inputTokens,
        outputTokens: outputTokens,
      );
    }

    return switch (result) {
      StructuredSuccess(:final value) => FragmentAiReply(
        content: jsonEncode(value),
        inputTokens: inputTokens,
        outputTokens: outputTokens,
      ),
      StructuredFailure(:final violations) =>
        // StructuredOutput 内部已按 ≤2 次重试仍失败；转业务异常，
        // 不再触发任务层重试（避免双重重试放大调用量）。
        throw FragmentOptimizeException(
          'AI 输出不符合约定格式：${violations.map((v) => '${v.path}：${v.message}').join('；')}',
          inputTokens: inputTokens,
          outputTokens: outputTokens,
        ),
    };
  }
}

/// 生产默认实现；测试以脚本化假实现 override。
final fragmentAiInvokerProvider = Provider<FragmentAiInvoker>(
  (ref) => StructuredOutputInvoker(),
);

/// 选取用于优化的厂商与模型：取首个配置了 Key 的厂商的可用对话模型。
/// 无可用模型返回 null（由调用方决定提示文案）。
Future<({ProviderRow provider, ModelRow model})?> pickOptimizeModel(
  AppDatabase db,
) async {
  return (await ChatModelAvailability(db).get()).firstOrNull;
}

/// AI 就绪状态摘要（录入页/详情页置灰与提示用）。
class OptimizeAiContext {
  const OptimizeAiContext({required this.providerName, required this.modelId});

  final String providerName;
  final String modelId;
}

/// 持续监听厂商与模型配置；未就绪时发出 null，避免抛错触发自动重试。
/// 数据库未注入（冒烟壳层）时以 AsyncError 结束。
final optimizeAiContextProvider = StreamProvider<OptimizeAiContext?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ChatModelAvailability(db).watch().map((choices) {
    final pick = choices.firstOrNull;
    if (pick == null) return null;
    return OptimizeAiContext(
      providerName: pick.provider.name,
      modelId: pick.model.modelId,
    );
  });
});
