import 'dart:convert';

import '../llm/intensity.dart';

/// 内置思考强度预设种子（docs/02 A4）。params 的 JSON 序列化后直接入
/// intensity_presets.params。思考内容也占输出额度，强度越高上限越大。
abstract final class IntensitySeed {
  static const _presets = <(String, String, Map<String, Object>)>[
    (
      IntensityCodes.fast,
      '不思考',
      {
        'temperature': 0.7,
        'maxTokens': 8192,
        'extra': {ReasoningEffort.key: ReasoningEffort.none},
      },
    ),
    (
      IntensityCodes.standard,
      '低',
      {
        'maxTokens': 16384,
        'extra': {ReasoningEffort.key: 'low'},
      },
    ),
    (
      IntensityCodes.deep,
      '高',
      {
        'maxTokens': 32768,
        'extra': {ReasoningEffort.key: 'high'},
      },
    ),
    (
      IntensityCodes.max,
      '最高',
      {
        'maxTokens': 65536,
        'extra': {ReasoningEffort.key: 'max'},
      },
    ),
    (
      IntensityCodes.custom,
      '自定义',
      {
        'maxTokens': 32768,
        'extra': {ReasoningEffort.key: 'high'},
      },
    ),
  ];

  /// 旧版本种子的原始参数：仍是这些值说明用户没改过，可以安全升级。
  static const legacyParams = <String, String>{
    IntensityCodes.fast: '{"temperature":0.3,"maxTokens":2048}',
    IntensityCodes.standard: '{"temperature":0.7,"maxTokens":4096}',
    IntensityCodes.deep:
        '{"temperature":0.5,"maxTokens":8192,'
        '"extra":{"stepByStep":true,"vendorReasoning":"auto"}}',
    IntensityCodes.custom: '{"temperature":0.7,"maxTokens":4096}',
  };

  static List<({String code, String name, String paramsJson})> all() => [
    for (final (code, name, params) in _presets)
      (code: code, name: name, paramsJson: jsonEncode(params)),
  ];
}
