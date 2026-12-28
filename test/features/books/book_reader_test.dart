// 书籍阅读页：长内容可滚动（回归 v0.6 无法下滑的问题）。
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/features/books/pages/book_detail_page.dart';
import 'package:creative_kb/features/books/pages/book_reader_page.dart';
import 'package:creative_kb/features/books/providers/books_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 章节 id 从 0 起，正文由 [contents] 提供。
Widget _reader(List<String> contents, {int initialIndex = 0}) => ProviderScope(
  overrides: [
    chapterContentProvider.overrideWith((ref, id) async => contents[id]),
  ],
  child: MaterialApp(
    home: BookReaderPage(
      chapters: [
        for (var i = 0; i < contents.length; i++)
          ChapterHead(id: i, title: '第${i + 1}章'),
      ],
      initialIndex: initialIndex,
    ),
  ),
);

void main() {
  testWidgets('长章节可以上下滚动，并且只排版看得见的段落', (tester) async {
    final longText = List.generate(
      2000,
      (i) => '## 第 $i 节\n\n这是第 $i 节的内容，用于验证阅读页可以正常上下滚动。',
    ).join('\n\n');
    await tester.pumpWidget(_reader([longText]));
    await tester.pumpAndSettle();
    expect(find.text('第 0 节'), findsOneWidget);
    expect(find.byType(SelectableText).evaluate().length, lessThan(80));

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('上一章、下一章、方向键与目录都能切换章节', (tester) async {
    await tester.pumpWidget(_reader(['正文0', '正文1', '正文2'], initialIndex: 1));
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
