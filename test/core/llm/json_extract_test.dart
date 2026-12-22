// 从模型原始输出提取 JSON 的规则（docs/01 第五节）。
import 'package:creative_kb/core/llm/json_extract.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('跳过推理段、围栏与说明文字', () {
    expect(extractJson('<think>先想 {"a":0}</think>\n{"a":1}').value, {'a': 1});
    expect(extractJson('好的：\n```json\n{"a":1}\n```\n完毕').value, {'a': 1});
  });

  test('说明文字里的 [1] 不会被当成结果', () {
    expect(extractJson('参考 [1] 整理：{"a":[2]}').value, {
      'a': [2],
    });
    expect(extractJson('参考 [未闭合 {"a":1}').value, {'a': 1});
  });

  test('正文里的围栏和括号不影响配对', () {
    expect(extractJson(r'结果 {"a":"```}\"{"} 完').value, {'a': '```}"{'});
  });

  test('对象没有闭合时报告被截断', () {
    final result = extractJson('{"items":[{"title":"半');
    expect(result.ok, isFalse);
    expect(result.error, contains('截断'));
  });

  test('没有 JSON 时给出原因', () {
    expect(extractJson('抱歉，我做不到').ok, isFalse);
  });

  test('decodeStringList 宽容处理损坏数据', () {
    expect(decodeStringList('["甲"," 乙 ","",null,3]'), ['甲', '乙', '3']);
    expect(decodeStringList('{"a":1}'), isEmpty);
    expect(decodeStringList('坏数据'), isEmpty);
  });
}
