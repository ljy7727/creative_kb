// 结构化输出（docs/01 第五节 / docs/02 A1）：
// 剥离 ```json 围栏 → jsonDecode → 按 Schema 校验必填与类型 → 失败拼错误重试 ≤2。
import 'intensity.dart';
import 'json_extract.dart';
import 'llm_client.dart';
import 'providers.dart';

export 'json_extract.dart' show JsonExtraction, extractJson;

// ---------------------------------------------------------------------------
// Schema 定义
// ---------------------------------------------------------------------------

/// 校验失败的错误项。path 形如 `$.items[0].title`；message 为中文描述。
class SchemaViolation {
  const SchemaViolation({required this.path, required this.message});

  final String path;
  final String message;

  @override
  String toString() => '$path: $message';
}

/// 轻量 JSON Schema：递归对象字段 + 数组元素 + 基础类型；未知字段不限制
/// （模型可能补输出额外说明字段，强约束反而易碎）。
class StructSchema {
  const StructSchema.object({
    required this.properties,
    this.required = const <String>{},
  }) : type = 'object',
       items = null;

  const StructSchema.array({required this.items})
    : type = 'array',
      properties = const <String, StructSchema>{},
      required = const <String>{};

  const StructSchema.string() : this._('string');
  const StructSchema.number() : this._('number');
  const StructSchema.integer() : this._('integer');
  const StructSchema.boolean() : this._('boolean');
  const StructSchema.any() : this._('any');

  const StructSchema._(this.type)
    : properties = const <String, StructSchema>{},
      required = const <String>{},
      items = null;

  final String type; // object|array|string|number|integer|boolean|any
  final Map<String, StructSchema> properties;
  final Set<String> required;
  final StructSchema? items;

  /// 供提示词展示的最小 JSON Schema 描述（系统提示词需附 Schema 说明）。
  Map<String, dynamic> toPromptJson() {
    switch (type) {
      case 'object':
        return <String, dynamic>{
          'type': 'object',
          'properties': {
            for (final e in properties.entries) e.key: e.value.toPromptJson(),
          },
          'required': required.toList(),
        };
      case 'array':
        return <String, dynamic>{
          'type': 'array',
          'items': items!.toPromptJson(),
        };
      default:
        return <String, dynamic>{'type': type};
    }
  }
}

/// 递归校验 [value] 是否满足 [schema]；返回全部错误（为空即通过）。
List<SchemaViolation> validateStruct(
  Object? value,
  StructSchema schema, {
  String path = r'$',
}) {
  final violations = <SchemaViolation>[];
  switch (schema.type) {
    case 'object':
      if (value is! Map<String, dynamic>) {
        violations.add(
          SchemaViolation(
            path: path,
            message: '应为 JSON 对象（object），实际为 ${_typeName(value)}',
          ),
        );
        return violations;
      }
      for (final key in schema.required) {
        if (!value.containsKey(key)) {
          violations.add(
            SchemaViolation(path: '$path.$key', message: '缺少必填字段'),
          );
        }
      }
      for (final entry in schema.properties.entries) {
        if (!value.containsKey(entry.key)) continue;
        violations.addAll(
          validateStruct(
            value[entry.key],
            entry.value,
            path: '$path.${entry.key}',
          ),
        );
      }
      return violations;
    case 'array':
      if (value is! List) {
        violations.add(
          SchemaViolation(
            path: path,
            message: '应为 JSON 数组（array），实际为 ${_typeName(value)}',
          ),
        );
        return violations;
      }
      final itemSchema = schema.items;
      if (itemSchema != null) {
        for (var i = 0; i < value.length; i++) {
          violations.addAll(
            validateStruct(value[i], itemSchema, path: '$path[$i]'),
          );
        }
      }
      return violations;
    case 'string':
      if (value is! String) {
        violations.add(
          SchemaViolation(path: path, message: '应为字符串，实际为 ${_typeName(value)}'),
        );
      }
      return violations;
    case 'number':
      if (value is! num) {
        violations.add(
          SchemaViolation(path: path, message: '应为数字，实际为 ${_typeName(value)}'),
        );
      }
      return violations;
    case 'integer':
      if (value is! num || value % 1 != 0) {
        violations.add(
          SchemaViolation(path: path, message: '应为整数，实际为 ${_typeName(value)}'),
        );
      }
      return violations;
    case 'boolean':
      if (value is! bool) {
        violations.add(
          SchemaViolation(path: path, message: '应为布尔值，实际为 ${_typeName(value)}'),
        );
      }
      return violations;
    default:
      return violations; // any 不校验
  }
}

String _typeName(Object? value) {
  if (value == null) return 'null';
  if (value is String) return '字符串';
  if (value is num) return '数字';
  if (value is bool) return '布尔值';
  if (value is List) return '数组';
  if (value is Map) return '对象';
  return value.runtimeType.toString();
}

// ---------------------------------------------------------------------------
// StructuredOutput 请求器
// ---------------------------------------------------------------------------

/// 结构化输出三态结果：成功 / 校验失败（重试耗尽）/ 传输异常（抛 LlmException）。
sealed class StructuredResult<T> {
  const StructuredResult();
}

class StructuredSuccess<T> extends StructuredResult<T> {
  const StructuredSuccess({
    required this.value,
    required this.rawText,
    required this.usage,
  });

  final T value;

  /// 模型原始输出（含围栏），排查用。
  final String rawText;

  /// 最后一次请求的用量；含重试的累计值请用 request 的 onUsage。
  final UsageInfo usage;
}

class StructuredFailure<T> extends StructuredResult<T> {
  const StructuredFailure({
    required this.violations,
    required this.attempts,
    this.rawText,
  });

  final List<SchemaViolation> violations;
  final String? rawText;

  /// 实际发起的请求次数（1 + 重试次数）。
  final int attempts;
}

/// 统一结构化输出口。
class StructuredOutput {
  StructuredOutput({required this.client, this.maxRetries = 2});

  static const truncatedMessage = '输出达到长度上限被截断，请缩短原文、换更高的思考强度或调大单次上限';

  /// 底层对话客户端（只读公开字段，命名参数 client 保持不变）。
  final LlmClient client;

  /// 校验失败自动重试上限（docs/01 第五节：≤2 次）。
  final int maxRetries;

  /// 发起一次结构化输出请求。
  ///
  /// [messages] 的系统提示词应已要求「只输出 JSON」；本方法负责剥离围栏、
  /// 校验与失败重试（把校验错误拼回消息）。网络/接口异常原样抛出类型化
  /// LlmException（计入任务级网络重试，与本校验重试相互独立）。
  ///
  /// [onDelta] 只在首次尝试时回调，重试修正不重复推送流式文本。
  /// [onActivity] 每次尝试收到任何流式片段都会回调；从中抛异常即中止请求。
  /// [onUsage] 每次请求返回后回调一次（含校验失败的尝试），供调用方累计记账。
  Future<StructuredResult<T>> request<T>({
    required ProviderConfig provider,
    required String model,
    required List<ChatMessage> messages,
    required StructSchema schema,
    required T Function(Map<String, dynamic> json) decode,
    IntensityParams? intensity,
    void Function(String delta)? onDelta,
    void Function()? onActivity,
    void Function(UsageInfo usage)? onUsage,
  }) async {
    final p = intensity?.toChatParams();
    var convo = List<ChatMessage>.of(messages);
    var attempt = 0;
    String? lastRaw;
    var violations = const <SchemaViolation>[];

    while (true) {
      final result = await client.chat(
        provider: provider,
        model: model,
        messages: convo,
        temperature: p?.temperature,
        topP: p?.topP,
        maxTokens: p?.maxTokens,
        extra: p?.extra,
        onDelta: onDelta == null && onActivity == null
            ? null
            : (delta) {
                onActivity?.call();
                if (attempt == 0 && delta.isNotEmpty) onDelta?.call(delta);
              },
      );
      onUsage?.call(result.usage);
      lastRaw = result.content;
      violations = _check(lastRaw, schema);
      if (violations.isEmpty) {
        // 校验已通过，decode 只做产物映射；防御性捕获映射异常按校验失败处理。
        try {
          final extracted = extractJson(lastRaw);
          final value = decode(extracted.value! as Map<String, dynamic>);
          return StructuredSuccess<T>(
            value: value,
            rawText: lastRaw,
            usage: result.usage,
          );
        } catch (e) {
          violations = [SchemaViolation(path: r'$', message: '结果映射失败：$e')];
        }
      }
      // 撞上输出上限时，同样的上限重试只会再截断一次并重复计费。
      if (result.finishReason == 'length') {
        return StructuredFailure<T>(
          violations: const [
            SchemaViolation(path: r'$', message: truncatedMessage),
          ],
          attempts: attempt + 1,
          rawText: lastRaw,
        );
      }
      if (attempt >= maxRetries) {
        return StructuredFailure<T>(
          violations: violations,
          attempts: attempt + 1,
          rawText: lastRaw,
        );
      }
      final errorText = violations
          .map((v) => '- ${v.path}：${v.message}')
          .join('\n');
      convo = [
        ...convo,
        ChatMessage.assistant(lastRaw),
        ChatMessage.user(
          '你的输出未通过 JSON Schema 校验，错误如下：\n$errorText\n'
          '请修正后重新输出，只输出符合要求的 JSON 本体，'
          '不要包含任何解释文字或代码围栏。',
        ),
      ];
      attempt++;
    }
  }

  /// 提取 + 校验；返回空列表表示通过。
  List<SchemaViolation> _check(String raw, StructSchema schema) {
    final extraction = extractJson(raw);
    if (!extraction.ok) {
      return [SchemaViolation(path: r'$', message: extraction.error!)];
    }
    if (extraction.value is! Map<String, dynamic>) {
      return [const SchemaViolation(path: r'$', message: '顶层应为 JSON 对象')];
    }
    return validateStruct(extraction.value, schema);
  }
}
