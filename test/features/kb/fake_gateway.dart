import 'dart:collection';

import 'package:creative_kb/features/kb/services/kb_ai_gateway.dart';

/// 伪造 AI 网关：按脚本回放响应、记录调用参数（docs/03：伪造 riverpod 覆盖/假客户端）。
class FakeKbAiGateway implements KbAiGateway {
  FakeKbAiGateway(List<String> responses, {this.embedVector = const [1.0, 0.0]})
    : _responses = Queue<String>.from(responses);

  final Queue<String> _responses;
  final List<double> embedVector;

  int completeCalls = 0;
  int embedCalls = 0;
  String lastSystem = '';
  String lastUser = '';
  double? lastTemperature;
  Map<String, dynamic>? lastExtra;
  int? lastMaxTokens;

  void enqueue(String text) => _responses.add(text);

  bool get hasPendingResponse => _responses.isNotEmpty;

  @override
  Future<KbAiCompletion> complete({
    required String system,
    required String user,
    double? temperature,
    double? topP,
    int? maxTokens,
    Map<String, dynamic>? extra,
    void Function(String delta)? onDelta,
  }) async {
    completeCalls++;
    lastSystem = system;
    lastUser = user;
    lastTemperature = temperature;
    lastExtra = extra;
    lastMaxTokens = maxTokens;
    onDelta?.call(_responses.first);
    return KbAiCompletion(
      text: _responses.removeFirst(),
      model: 'deepseek-chat',
      providerName: 'DeepSeek',
      inputTokens: 100,
      outputTokens: 200,
    );
  }

  @override
  Future<({String providerName, String model})?> currentModel() async =>
      (providerName: 'DeepSeek', model: 'deepseek-chat');

  @override
  Future<List<double>> embed({
    required String model,
    required String text,
  }) async {
    embedCalls++;
    return embedVector;
  }
}
