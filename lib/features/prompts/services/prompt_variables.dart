import '../models/prompt_models.dart';

/// {{变量}} 标注与填充（docs/02 模块C「变量提取」）。
/// 语法：{{变量名}}，变量名内不含花括号与换行；未填值的变量保留原标注。

final RegExp _variablePattern = RegExp(r'\{\{\s*([^{}\n]+?)\s*\}\}');

/// 提取正文中已标注的变量名：去重且保持首次出现顺序。
List<String> extractVariableNames(String body) {
  final names = <String>[];
  for (final match in _variablePattern.allMatches(body)) {
    final name = match.group(1)!;
    if (!names.contains(name)) names.add(name);
  }
  return names;
}

/// 用 [values] 填充变量；没有对应值的变量保留 {{}} 标注，便于继续编辑。
String fillVariables(String body, Map<String, String> values) {
  return body.replaceAllMapped(_variablePattern, (match) {
    final name = match.group(1)!;
    final value = values[name];
    if (value == null || value.isEmpty) return match.group(0)!;
    return value;
  });
}

/// 列出尚未填值的变量名。
List<String> missingVariables(String body, Map<String, String> values) => [
  for (final name in extractVariableNames(body))
    if (values[name] == null || values[name]!.isEmpty) name,
];

/// 把变量名在正文中的裸出现包成 {{变量名}}；已有的 {{}} 区间原样保留。
String annotateVariables(String body, Iterable<String> names) {
  final cleanNames = [
    for (final name in names)
      if (name.trim().isNotEmpty) name.trim(),
  ];
  if (cleanNames.isEmpty) return body;

  final buffer = StringBuffer();
  var last = 0;
  for (final match in _variablePattern.allMatches(body)) {
    _annotatePlain(buffer, body.substring(last, match.start), cleanNames);
    buffer.write(match.group(0));
    last = match.end;
  }
  _annotatePlain(buffer, body.substring(last), cleanNames);
  return buffer.toString();
}

/// 一次扫描完成替换，长名优先：「主角名」不会再被「主角」拆开。
void _annotatePlain(StringBuffer out, String chunk, List<String> names) {
  final sorted = [...names]..sort((a, b) => b.length.compareTo(a.length));
  final pattern = RegExp(sorted.map(RegExp.escape).join('|'));
  out.write(chunk.replaceAllMapped(pattern, (m) => '{{${m.group(0)}}}'));
}

/// 变量清单以正文里的标注为准，说明取自变量表：正文删掉的变量不再列出，
/// 说明仍留在库里，回滚到旧版本时会重新出现。
List<PromptVariable> resolveVariables({
  required String variablesJson,
  required String body,
}) {
  final descriptions = {
    for (final variable in PromptVariable.decode(variablesJson))
      variable.name: variable.desc,
  };
  return [
    for (final name in extractVariableNames(body))
      PromptVariable(name: name, desc: descriptions[name] ?? ''),
  ];
}
