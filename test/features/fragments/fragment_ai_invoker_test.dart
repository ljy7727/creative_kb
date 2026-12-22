// 灵感优化调用缝：重试只在一层进行，失败与重试消耗的 token 都要上报。
import 'package:creative_kb/core/llm/intensity.dart';
import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/features/fragments/models/fragment_models.dart';
import 'package:creative_kb/features/fragments/services/fragment_ai_invoker.dart';
import 'package:flutter_test/flutter_test.dart';

class _Keys extends SecureKeys {
  @override
  Future<String?> read(String keyRef) async => 'key';
}

class _Client implements LlmClient {
  _Client(this.replies);

  /// 字符串为正常回复，异常对象则抛出。
  final List<Object> replies;
  int calls = 0;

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
    final reply = replies[calls++];
    if (reply is! String) throw reply;
    return ChatResult(
      content: reply,
      usage: const UsageInfo(inputTokens: 10, outputTokens: 5),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _request = FragmentAiRequest(
  systemPrompt: 's',
  userPrompt: 'u',
  providerName: 'p',
  baseUrl: 'https://example.invalid',
  keyRef: 'k',
  modelId: 'm',
  params: IntensityParams(),
);

void main() {
  Future<FragmentAiReply> run(_Client client) => StructuredOutputInvoker(
    client: client,
    secureKeys: _Keys(),
  ).invoke(_request);

  test('空 items 等业务校验失败也只重试到 3 次，用量全额带回', () async {
    final client = _Client(List.filled(9, '{"items":[]}'));
    await expectLater(
      run(client),
      throwsA(
        isA<FragmentOptimizeException>()
            .having((e) => e.inputTokens, 'inputTokens', 30)
            .having((e) => e.outputTokens, 'outputTokens', 15),
      ),
    );
    expect(client.calls, 3);
  });

  test('重试后成功：累计全部尝试的用量', () async {
    final reply = await run(
      _Client(['不是 JSON', '{"items":[{"title":"标题","content":"正文"}]}']),
    );
    expect(reply.inputTokens, 20);
    expect(reply.outputTokens, 10);
    expect(parseOptimizeOutput(reply.content).single.title, '标题');
  });

  test('重试途中断网：已消耗的用量不丢失', () async {
    await expectLater(
      run(_Client(['不是 JSON', LlmNetworkException('断网')])),
      throwsA(
        isA<FragmentOptimizeException>().having(
          (e) => e.inputTokens,
          'inputTokens',
          10,
        ),
      ),
    );
  });
}
