// 提示词模块 AI 调用的生产适配（docs/02 模块C、A5）：
// core/llm LlmClient 直调 + SecureKeys 读 Key + UsageLedger 额度防护与记账。
// JSON 契约解析/校验/重试由 PromptAiService 完成（prompt_ai_contracts.dart），
// 本适配器只负责一次原始文本调用；测试沿用假 invoker override，不经本文件。
import '../../../core/db/database.dart';
import '../../../core/llm/intensity.dart';
import '../../../core/llm/llm_client.dart';
import '../../../core/llm/model_availability.dart';
import '../../../core/llm/providers.dart';
import '../../../core/llm/structured_output.dart';
import '../../../core/storage/secure_keys.dart';
import '../../../core/tasks/usage_ledger.dart';
import 'prompt_ai_contracts.dart';

/// 生产实现：与 fragments 模块 StructuredOutputInvoker 同模式，但提示词模块
/// 自带契约重试，故不走 StructuredOutput 而直调 chat 取原始文本。
class LlmPromptAiInvoker implements PromptAiInvoker {
  LlmPromptAiInvoker(
    AppDatabase db, {
    LlmClient? client,
    SecureKeys? secureKeys,
  }) : _db = db,
       _client = client ?? OpenAiCompatLlmClient(),
       _secureKeys = secureKeys ?? SecureKeys(),
       _ledger = UsageLedger(db);

  final AppDatabase _db;
  final LlmClient _client;
  final SecureKeys _secureKeys;
  final UsageLedger _ledger;

  @override
  Future<String> invoke({
    required PromptAiOperation operation,
    required String systemPrompt,
    required String userPrompt,
    required String intensityCode,
  }) async {
    final taskType = operation.taskType;
    final blocked = await _ledger.blockIfExceeded(
      module: 'prompts',
      taskType: taskType,
      presetCode: intensityCode,
    );
    if (blocked != null) throw PromptAiException(blocked);

    final pick = await _pickModel();
    if (pick == null) {
      throw PromptAiException('先到「设置 → 模型厂商」填写 API Key 并启用一个模型');
    }
    final apiKey = await _secureKeys.read(pick.$1.keyRef!);
    if (apiKey == null || apiKey.isEmpty) {
      throw PromptAiException('未找到厂商「${pick.$1.name}」的 API Key，请到设置中重新保存');
    }

    final params = await _resolveIntensity(intensityCode);
    final cap = await _ledger.singleTaskTokenCap();
    final chatParams = params.toChatParams(maxTokensCap: cap);

    final stopwatch = Stopwatch()..start();
    try {
      final result = await _client.chat(
        provider: ProviderConfig(
          name: pick.$1.name,
          baseUrl: pick.$1.baseUrl,
          apiKey: apiKey,
        ),
        model: pick.$2.modelId,
        messages: [
          ChatMessage.system(systemPrompt),
          ChatMessage.user(userPrompt),
        ],
        temperature: chatParams.temperature,
        topP: chatParams.topP,
        maxTokens: chatParams.maxTokens,
        extra: chatParams.extra,
      );
      stopwatch.stop();
      await _ledger.writeTaskReports(
        module: 'prompts',
        taskType: taskType,
        reports: [
          UsageReport(
            providerName: pick.$1.name,
            model: pick.$2.modelId,
            presetCode: intensityCode,
            inputTokens: result.usage.inputTokens,
            outputTokens: result.usage.outputTokens,
            durationMs: stopwatch.elapsedMilliseconds,
          ),
        ],
        status: UsageStatus.ok,
      );
      // 截断的 JSON 必然不合契约，同样的上限重试只会重复计费。
      if (result.finishReason == 'length' && !extractJson(result.content).ok) {
        throw PromptAiException(StructuredOutput.truncatedMessage);
      }
      return result.content;
    } catch (error) {
      stopwatch.stop();
      if (error is PromptAiException) rethrow;
      await _ledger.writeTaskReports(
        module: 'prompts',
        taskType: taskType,
        reports: const [],
        status: UsageStatus.error,
        error: error.toString(),
        fallbackDurationMs: stopwatch.elapsedMilliseconds,
      );
      throw PromptAiException('AI 调用失败：$error');
    }
  }

  /// 取第一个「已存 Key 且有启用对话模型」的厂商及其首个可用对话模型
  /// （与 fragments pickOptimizeModel / kb hasUsableChatModel 同语义）。
  Future<(ProviderRow, ModelRow)?> _pickModel() async {
    final choice = (await ChatModelAvailability(_db).get()).firstOrNull;
    return choice == null ? null : (choice.provider, choice.model);
  }

  /// code → IntensityParams：intensity_presets 表未命中或参数非法时按默认（不设限）。
  Future<IntensityParams> _resolveIntensity(String code) async {
    final presets = await _db.intensityPresetsDao.byCode(code);
    if (presets == null) return const IntensityParams();
    return IntensityParams.fromJsonString(presets.params);
  }
}
