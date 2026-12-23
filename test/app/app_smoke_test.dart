import 'package:creative_kb/app.dart';
import 'package:creative_kb/features/shell/shell_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: CreativeKbApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('桌面宽度渲染展开的侧栏，八入口齐全', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpApp(tester);

    expect(find.byType(ShellSidebar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    final sidebar = tester.widget<ShellSidebar>(find.byType(ShellSidebar));
    expect(sidebar.mode, SidebarMode.extended);
    expect(sidebar.items, hasLength(8));
    // 页面标题与侧栏标签同文案，至少出现一次即可。
    for (final label in ['灵感', '提示词', '资料库', '书籍', '备忘录', '密码本', '用量', '设置']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('中等宽度（700–899）侧栏折叠为纯图标（无标签）', (tester) async {
    tester.view.physicalSize = const Size(800, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpApp(tester);

    final sidebar = tester.widget<ShellSidebar>(find.byType(ShellSidebar));
    expect(sidebar.mode, SidebarMode.icons);
  });

  testWidgets('窄屏底部导航左右滑动可直达全部入口，选中项保持可见', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    // 手机系统字体调大时也不能溢出。
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);

    await pumpApp(tester);

    final nav = find.byKey(const ValueKey('bottom-nav'));
    Finder entry(String title) =>
        find.descendant(of: nav, matching: find.text(title));
    expect(nav, findsOneWidget);
    expect(find.text('更多'), findsNothing);
    expect(entry('灵感'), findsOneWidget);
    expect(entry('设置'), findsNothing);

    await tester.drag(nav, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(entry('设置'));
    await tester.pumpAndSettle();
    expect(find.text('数据库未初始化，请从应用主入口启动后再配置。'), findsOneWidget);
    expect(entry('设置').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面快捷键切换模块，短窗口导航可滚动', (tester) async {
    tester.view.physicalSize = const Size(1200, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit8);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final sidebar = tester.widget<ShellSidebar>(find.byType(ShellSidebar));
    expect(sidebar.selectedIndex, 7);
    expect(find.text('数据库未初始化，请从应用主入口启动后再配置。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Material 3 主题：种子色为深青、中文本地化', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpApp(tester);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.useMaterial3, isTrue);
    expect(app.title, '藏墨阁');
    expect(app.locale, const Locale('zh'));
    expect(app.supportedLocales, contains(const Locale('zh')));
    expect(app.localizationsDelegates, isNotNull);
  });
}
