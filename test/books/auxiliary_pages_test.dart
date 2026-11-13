import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/features/books/pages/books_page.dart';
import 'package:creative_kb/features/books/providers/books_providers.dart';
import 'package:creative_kb/features/memos/pages/memos_page.dart';
import 'package:creative_kb/features/memos/providers/memos_providers.dart';
import 'package:creative_kb/features/passwords/pages/passwords_page.dart';
import 'package:creative_kb/features/passwords/providers/passwords_providers.dart';
import 'package:creative_kb/shared/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 10, 27, 9, 30);
  final book = BookRow(
    id: 1,
    title: '创作参考：${'长书名' * 20}',
    author: 'Author Alpha',
    kind: 'imported',
    sourceUrl: '',
    builtinKey: '',
    createdAt: now,
    updatedAt: now,
  );
  final memo = MemoRow(
    id: 1,
    title: '分镜笔记',
    content: '雨夜里的灯光与倒影',
    images: '["local-image.png"]',
    createdAt: now,
    updatedAt: now,
  );
  final password = PasswordEntryRow(
    id: 1,
    name: '创作平台 ${'长名称' * 20}',
    fieldsEnc: 'encrypted-fields-never-render',
    noteEnc: 'encrypted-note-never-render',
    createdAt: now,
    updatedAt: now,
  );

  Future<void> pumpPage(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(320, 740),
    bool empty = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          booksStreamProvider.overrideWith(
            (_) => Stream.value(empty ? <BookRow>[] : [book]),
          ),
          memosStreamProvider.overrideWith(
            (_) => Stream.value(empty ? <MemoRow>[] : [memo]),
          ),
          passwordEntriesStreamProvider.overrideWith(
            (_) => Stream.value(empty ? <PasswordEntryRow>[] : [password]),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('书架窄屏长书名不溢出，按作者搜索并从无结果恢复', (tester) async {
    await pumpPage(tester, const BooksPage());
    expect(tester.takeException(), isNull);
    expect(find.text(book.title), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' ALPHA ');
    await tester.pumpAndSettle();
    expect(find.text(book.title), findsOneWidget);
    expect(find.text('找到 1 / 1 本书'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的书籍'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text(book.title), findsOneWidget);
    expect(find.byTooltip('清空搜索'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('备忘录按正文搜索，保留图片数与更新时间', (tester) async {
    await pumpPage(tester, const MemosPage());
    expect(find.textContaining('1 张图片'), findsOneWidget);
    expect(find.textContaining('10-27 09:30'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '倒影');
    await tester.pumpAndSettle();
    expect(find.text('分镜笔记'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的备忘录'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('分镜笔记'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('密码本长名称不溢出，搜索不解密或展示字段与备注', (tester) async {
    await pumpPage(tester, const PasswordsPage());
    expect(find.text(password.name), findsOneWidget);
    expect(find.textContaining('内容已加密'), findsOneWidget);
    expect(find.textContaining(password.fieldsEnc), findsNothing);
    expect(find.textContaining(password.noteEnc!), findsNothing);
    await tester.enterText(find.byType(TextField), password.fieldsEnc);
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的条目'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text(password.name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('短视口仍可滚动找到备忘录，模拟键盘压缩后的空间', (tester) async {
    await pumpPage(tester, const MemosPage(), size: const Size(320, 360));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(find.text('分镜笔记').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏书架保留文件和链接导入入口', (tester) async {
    await pumpPage(tester, const BooksPage());
    await tester.tap(find.text('导入书籍'));
    await tester.pumpAndSettle();
    expect(find.text('从 TXT / MD 文件导入').hitTestable(), findsOneWidget);
    expect(find.text('从网页链接导入').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (page, title, action) in <(Widget, String, String)>[
    (const BooksPage(), '书架还是空的', '新建书籍'),
    (const MemosPage(), '还没有备忘录', '新建备忘录'),
    (const PasswordsPage(), '密码本还是空的', '新建条目'),
  ]) {
    testWidgets('$title：短视口空态可滚动到新建操作', (tester) async {
      await pumpPage(tester, page, size: const Size(320, 360), empty: true);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text(title).hitTestable(), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, action).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
