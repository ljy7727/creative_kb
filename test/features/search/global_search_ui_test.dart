import 'package:creative_kb/app.dart';
import 'package:creative_kb/core/db/app_setting_keys.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/features/memos/pages/memo_edit_page.dart';
import 'package:creative_kb/features/search/pages/global_search_dialog.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:creative_kb/features/shell/shell_sidebar.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.inMemory();
    await db.memosDao.add(
      MemosCompanion.insert(
        title: const Value('周末待办'),
        content: const Value('整理青云宗人物表'),
      ),
    );
  });

  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          startupUpdateProvider.overrideWith((ref) async => null),
        ],
        child: const CreativeKbApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pressCtrlK(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('Ctrl+K 搜索并回车打开备忘录', (tester) async {
    await pumpApp(tester, const Size(1440, 960));
    await pressCtrlK(tester);
    expect(find.byType(GlobalSearchPanel), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('global-search-field')),
      '青云宗',
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('备忘录 · 1'), findsOneWidget);
    expect(find.text('周末待办'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(GlobalSearchPanel), findsNothing);
    expect(find.byType(MemoEditPage), findsOneWidget);
  });

  testWidgets('方向键选择模块并跳转', (tester) async {
    await pumpApp(tester, const Size(1440, 960));
    await tester.tap(find.byKey(const ValueKey('sidebar-global-search')));
    await tester.pumpAndSettle();
    // 空查询列出八个模块，向下两次选中「资料库」。
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final sidebar = tester.widget<ShellSidebar>(find.byType(ShellSidebar));
    expect(sidebar.selectedIndex, 2);
  });

  testWidgets('无结果时给出提示，输入模块名可匹配模块', (tester) async {
    await pumpApp(tester, const Size(900, 600));
    await pressCtrlK(tester);
    final field = find.byKey(const ValueKey('global-search-field'));
    await tester.enterText(field, '查无此词');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.textContaining('没有找到'), findsOneWidget);

    await tester.enterText(field, '设置');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('global-search-module-7')));
    await tester.pumpAndSettle();
    expect(find.text('使用背景图片'), findsOneWidget);
  });

  testWidgets('手机底部导航滑到末尾可打开全屏搜索', (tester) async {
    await pumpApp(tester, const Size(390, 844));
    final nav = find.byKey(const ValueKey('bottom-nav'));
    await tester.drag(nav, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-search')));
    await tester.pumpAndSettle();
    expect(find.byType(GlobalSearchPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('外观切换即时生效并持久化', (tester) async {
    await pumpApp(tester, const Size(1440, 960));
    tester.widget<ShellSidebar>(find.byType(ShellSidebar)).onSelected(7);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('经典配色'));
    await tester.tap(find.text('经典配色'));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('theme-classic-dark'));
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.brightness, Brightness.dark);
    expect(await db.appSettingsDao.get(AppSettingKeys.theme), 'classic-dark');
    expect(tester.takeException(), isNull);
  });

  test('关键词高亮：多处、不区分大小写、无词时原样', () {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);
    final span = highlightTerms('Abc 和 abc 与 x', ['ABC'], scheme);
    final parts = span.children!.cast<TextSpan>();
    expect(parts.where((p) => p.style != null).map((p) => p.text), [
      'Abc',
      'abc',
    ]);
    expect(span.toPlainText(), 'Abc 和 abc 与 x');
    expect(highlightTerms('原文', const [], scheme).text, '原文');
  });
}
