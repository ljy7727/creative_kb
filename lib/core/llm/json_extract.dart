// 从模型原始输出提取 JSON，以及宽容解码库内的 JSON 字符串数组。
// 全部 AI 契约（灵感/提示词/资料入库/检索词）共用这一份实现。
import 'dart:convert';

class JsonExtraction {
  const JsonExtraction(this.value) : error = null;
  const JsonExtraction.failure(this.error) : value = null;

  final Object? value;
  final String? error;

  bool get ok => error == null;
}

/// 提取规则：
/// 1. 去掉开头的 `<think>…</think>` 推理段；
/// 2. 整段就是 JSON 时直接解码；
/// 3. 否则按括号配对逐段尝试，围栏与前后说明文字自然被跳过；
///    契约顶层都是对象，因此先出现的数组（如「参考 [1]」）只作备选。
JsonExtraction extractJson(String raw) {
  final text = _stripThinking(raw);
  try {
    final whole = jsonDecode(text);
    if (whole is Map || whole is List) return JsonExtraction(whole);
  } on FormatException {
    // 含围栏或说明文字，走逐段扫描。
  }

  String? error;
  List<dynamic>? array;
  var from = 0;
  while (true) {
    final start = text.indexOf(_open, from);
    if (start < 0) break;
    final end = _balancedEnd(text, start);
    if (end < 0) {
      // 未闭合的「[」可能只是说明文字；未闭合的对象才是输出被截断。
      if (text[start] == '[' && text.indexOf('{', start) >= 0) {
        from = start + 1;
        continue;
      }
      error = 'JSON 括号不配对，输出被截断';
      break;
    }
    try {
      final value = jsonDecode(text.substring(start, end + 1));
      if (value is Map) return JsonExtraction(value);
      if (value is List) array ??= value;
    } on FormatException catch (e) {
      error ??= 'JSON 解析失败：${e.message}';
    }
    from = end + 1;
  }
  // 先有坏对象再有好数组时，数组不可能是契约要的结果。
  if (array != null && error == null) return JsonExtraction(array);
  return JsonExtraction.failure(error ?? '输出中未找到 JSON 内容');
}

final _open = RegExp(r'[{\[]');

String _stripThinking(String raw) {
  final text = raw.trim();
  if (!text.startsWith('<think')) return text;
  final close = text.indexOf('</think>');
  return close < 0 ? text : text.substring(close + 8).trim();
}

/// 从 [start]（必为 { 或 [）起扫描，返回与之配对的结束下标；未闭合返回 -1。
/// 字符串内的括号与转义不参与配对。
int _balancedEnd(String text, int start) {
  final open = text[start];
  final close = open == '{' ? '}' : ']';
  var depth = 0;
  var inString = false;
  var escaped = false;
  for (var i = start; i < text.length; i++) {
    final ch = text[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == r'\') {
        escaped = true;
      } else if (ch == '"') {
        inString = false;
      }
      continue;
    }
    if (ch == '"') {
      inString = true;
    } else if (ch == open) {
      depth++;
    } else if (ch == close) {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

/// 解析库内存放的 JSON 字符串数组（标签、关联名等）；损坏数据返回空列表。
List<String> decodeStringList(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item != null && '$item'.trim().isNotEmpty) '$item'.trim(),
    ];
  } on FormatException {
    return const [];
  }
}
