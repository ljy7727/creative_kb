// 书籍阅读页：长内容可滚动（回归 v0.6 无法下滑的问题）。
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/features/books/pages/book_detail_page.dart';
import 'package:creative_kb/features/books/pages/book_reader_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

BookChapterRow _chapter(int id, String title, String content) => BookChapterRow(
  id: id,
  bookId: 1,
  chapterIndex: id,
  title: title,
  content: content,
  createdAt: DateTime(2026),
);

void main() {
  testWidgets('长章节可以上下滚动', (tester) async {
    final longText = List.generate(
      80,
      (i) => '## 第 $i 节\n\n这是第 $i 节的内容，用于验证阅读页可以正常上下滚动。',
    ).join('\n\n');
    await tester.pumpWidget(
      MaterialApp(
        home: BookReaderPage(chapters: [_chapter(0, '测试章节', longText)]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    final scrollable = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Scrollable),
    );
    final state = tester.state<ScrollableState>(scrollable.first);
    final before = state.position.pixels;
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    final after = tester
        .state<ScrollableState>(scrollable.first)
        .position
        .pixels;
    expect(after, greaterThan(before));
  });

  testWidgets('上一章、下一章、方向键与目录都能切换章节', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BookReaderPage(
          chapters: [
            for (var i = 0; i < 3; i++) _chapter(i, '第${i + 1}章', '正文$i'),
          ],
          initialIndex: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.text('下一章'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.textContaining('正文2'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '下一章'))
          .onPressed,
      isNull,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('目录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第1章'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
  });

  test('章节预览去掉标记并保留链接文字', () {
    expect(
      chapterPreview('## 标题\n见[原文](https://a.b)与![图](x.png)'),
      '标题 见原文与[图片]',
    );
    expect(chapterPreview('  \n'), '（空章节）');
  });
}
