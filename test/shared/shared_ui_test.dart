// 共用界面工具：时间与数字格式、首行标题、离开前的未保存提醒。
import 'package:creative_kb/shared/dialogs.dart';
import 'package:creative_kb/shared/formats.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('friendlyTime 按今天、昨天、今年、往年分级显示', () {
    final now = DateTime(2026, 3, 1, 0, 30);
    String at(DateTime time) => friendlyTime(time, now: now);
    expect(at(DateTime(2026, 3, 1, 0, 5)), '今天 00:05');
    expect(at(DateTime(2026, 2, 28, 23, 59)), '昨天 23:59');
    expect(at(DateTime(2026, 1, 9, 8)), '1月9日 08:00');
    expect(at(DateTime(2025, 12, 31)), '2025年12月31日');
  });

  test('compactNumber 用万、亿并去掉多余的 .0', () {
    expect(compactNumber(9999), '9,999');
    expect(compactNumber(10000), '1万');
    expect(compactNumber(12345), '1.2万');
    expect(compactNumber(250000000), '2.5亿');
  });

  test('firstLine 跳过空行与标记，按字符截断不拆表情', () {
    expect(firstLine('\n## 标题\n正文', fallback: '无'), '标题');
    expect(firstLine(' \n ', fallback: '无'), '无');
    expect(firstLine('😀😀😀', fallback: '无', max: 2), '😀😀…');
  });

  testWidgets('UnsavedGuard：有改动先询问，无改动直接离开', (tester) async {
    var dirty = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => UnsavedGuard(
                  isDirty: () => dirty,
                  label: '章节',
                  child: Scaffold(appBar: AppBar(title: const Text('编辑页'))),
                ),
              ),
            ),
            child: const Text('打开'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.binding.handlePopRoute(); // 关掉询问 = 继续编辑
    await tester.pumpAndSettle();
    expect(find.text('编辑页'), findsOneWidget);

    dirty = false;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('编辑页'), findsNothing);
  });
}
