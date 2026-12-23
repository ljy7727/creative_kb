// 思考强度预设（docs/02 A4）：intensity_presets.params JSON 的类型化封装。
// 预设种子与落盘由 core/seed 负责，本文件只做参数消费：解析 → chat 参数。
import 'dart:convert';

import '../db/database.dart';

/// 内置预设 code（intensity_presets.code，docs/02 A4）。
abstract final class IntensityCodes {
  static const fast = 'fast';
  static const standard = 'standard';
  static const deep = 'deep';
  static const max = 'max';
  static const custom = 'custom';

  /// 由浅到深，界面按此顺序展示。
  static const all = <String>[fast, standard, deep, max, custom];
}

/// DeepSeek 的 reasoning_effort 取值：none 关闭思考，其余由浅到深。
/// 官方约定：思考时 temperature 不生效；思考内容也计入 max_tokens。
abstract final class ReasoningEffort {
  static const key = 'reasoning_effort';
  static const none = 'none';

  static const labels = <String, String>{
    none: '不思考',
    'low': '低',
    'high': '高',
    'max': '最高',
  };
}

/// 强度参数。JSON 形如：
/// `{"temperature":0.7,"topP":0.9,"maxTokens":4096,"extra":{...}}`。
class IntensityParams {
  const IntensityParams({
    this.code,
    this.temperature,
    this.topP,
    this.maxTokens,
    this.extra = const {},
  });

  /// 预设行 → 参数，保留档位 code 供记账。
  factory IntensityParams.fromPreset(IntensityPreset preset) =>
      IntensityParams.fromJsonString(preset.params, code: preset.code);

  factory IntensityParams.fromJson(Map<String, dynamic> json, {String? code}) =>
      IntensityParams(
        code: code,
        temperature: (json['temperature'] as num?)?.toDouble(),
        topP: (json['topP'] as num?)?.toDouble(),
        maxTokens: (json['maxTokens'] as num?)?.toInt(),
        extra: json['extra'] is Map
            ? Map<String, dynamic>.from(json['extra'] as Map)
            : const {},
      );

  /// 解析 intensity_presets.params；空串/非法 JSON/顶层非对象按默认（不设限）。
  factory IntensityParams.fromJsonString(String paramsJson, {String? code}) {
    try {
      final decoded = jsonDecode(paramsJson);
      if (decoded is Map<String, dynamic>) {
        return IntensityParams.fromJson(decoded, code: code);
      }
    } on Object {
      // 空串、非法 JSON 或字段类型不符：回落默认值，不阻断任务。
    }
    return IntensityParams(code: code);
  }

  /// 档位 code；仅用于记账与展示，不参与请求与序列化。
  final String? code;
  final double? temperature;
  final double? topP;
  final int? maxTokens;

  /// 附加参数：透传到请求体，如 [ReasoningEffort.key]；旧版本留下的
  /// [_internalKeys] 除外。
  final Map<String, dynamic> extra;

  /// 按「单次上限」封顶；[cap] 为 null 或非正数表示不限。
  IntensityParams capped(int? cap) {
    final current = maxTokens;
    if (cap == null || cap <= 0 || (current != null && current <= cap)) {
      return this;
    }
    return IntensityParams(
      code: code,
      temperature: temperature,
      topP: topP,
      maxTokens: cap,
      extra: extra,
    );
  }

  Map<String, dynamic> toJson() => {
    if (temperature != null) 'temperature': temperature,
    if (topP != null) 'topP': topP,
    if (maxTokens != null) 'maxTokens': maxTokens,
    if (extra.isNotEmpty) 'extra': extra,
  };

  String toJsonString() => jsonEncode(toJson());

  /// 映射为 LlmClient.chat 参数。[maxTokensCap] 为「单次上限」设置
  /// （docs/02 A5 封顶），与预设 maxTokens 取较小值。
  ChatParams toChatParams({int? maxTokensCap}) {
    final bodyExtra = <String, dynamic>{
      for (final entry in extra.entries)
        if (!_internalKeys.contains(entry.key)) entry.key: entry.value,
    };
    final presetMax = maxTokens;
    int? effectiveMax;
    if (presetMax != null && maxTokensCap != null) {
      effectiveMax = presetMax < maxTokensCap ? presetMax : maxTokensCap;
    } else {
      effectiveMax = presetMax ?? maxTokensCap;
    }
    return ChatParams(
      temperature: temperature,
      topP: topP,
      maxTokens: effectiveMax,
      extra: bodyExtra.isEmpty ? null : bodyExtra,
    );
  }

  /// 旧版本预设里的内部键，不是接口参数，不能进请求体。
  static const _internalKeys = <String>{'stepByStep', 'vendorReasoning'};
}

/// chat() 调用参数包（intensity → LlmClient 的映射结果）。
class ChatParams {
  const ChatParams({this.temperature, this.topP, this.maxTokens, this.extra});

  final double? temperature;
  final double? topP;
  final int? maxTokens;
  final Map<String, dynamic>? extra;
}
