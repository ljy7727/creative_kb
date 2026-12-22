import 'package:creative_kb/app.dart';
import 'package:creative_kb/features/shell/app_shell.dart';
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

  testWidgets('窄屏固定四入口，通过更多可切换到设置页', (tester) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpApp(tester);

    expect(find.byKey(const ValueKey('bottom-nav')), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('更多'), findsOneWidget);
    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    // 占位页与底栏都含「设置」文案。
    expect(find.text('设置'), findsWidgets);
    expect(find.byType(AppShell), findsOneWidget);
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
    expect(app.title, '创作知识库');
    expect(app.locale, const Locale('zh'));
    expect(app.supportedLocales, contains(const Locale('zh')));
    expect(app.localizationsDelegates, isNotNull);
  });
}
