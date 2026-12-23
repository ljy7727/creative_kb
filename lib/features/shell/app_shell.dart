import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/update/update_dialog.dart';
import '../../shared/breakpoints.dart';
import '../../shared/theme.dart';
import '../books/pages/books_page.dart';
import '../fragments/pages/fragments_page.dart';
import '../kb/pages/kb_page.dart';
import '../memos/pages/memos_page.dart';
import '../passwords/pages/passwords_page.dart';
import '../prompts/pages/prompts_page.dart';
import '../search/pages/global_search_dialog.dart';
import '../settings/pages/settings_page.dart';
import '../settings/providers/settings_providers.dart';
import '../usage/pages/usage_page.dart';
import 'shell_sidebar.dart';

/// 一级入口定义（docs/01 第四节）。
class ShellTab {
  const ShellTab({
    required this.title,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });

  final String title;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}

const _tabs = <ShellTab>[
  ShellTab(
    title: '灵感',
    icon: Icons.lightbulb_outline,
    selectedIcon: Icons.lightbulb,
    page: FragmentsPage(),
  ),
  ShellTab(
    title: '提示词',
    icon: Icons.auto_awesome_outlined,
    selectedIcon: Icons.auto_awesome,
    page: PromptsPage(),
  ),
  ShellTab(
    title: '资料库',
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2,
    page: KbPage(),
  ),
  ShellTab(
    title: '书籍',
    icon: Icons.auto_stories_outlined,
    selectedIcon: Icons.auto_stories,
    page: BooksPage(),
  ),
  ShellTab(
    title: '备忘录',
    icon: Icons.sticky_note_2_outlined,
    selectedIcon: Icons.sticky_note_2,
    page: MemosPage(),
  ),
  ShellTab(
    title: '密码本',
    icon: Icons.key_outlined,
    selectedIcon: Icons.key,
    page: PasswordsPage(),
  ),
  ShellTab(
    title: '用量',
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights,
    page: UsagePage(),
  ),
  ShellTab(
    title: '设置',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    page: SettingsPage(),
  ),
];

/// 响应式导航壳（docs/01 第四节）。页面用 IndexedStack 保状态，未访问页保持懒创建。
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  final Set<int> _visited = {0};
  final _shellFocus = FocusNode();
  bool _startupUpdateShown = false;

  @override
  void initState() {
    super.initState();
    // 启动自动检查更新（docs/02 A6，默认开）：延迟一帧等库就绪，只查一次。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startupUpdateCheck();
    });
  }

  Future<void> _startupUpdateCheck() async {
    if (_startupUpdateShown) return;
    _startupUpdateShown = true;
    try {
      final result = await ref.read(startupUpdateProvider.future);
      if (result == null || !result.hasUpdate || !mounted) return;
      await showUpdateDialog(context, result);
    } catch (_) {
      // 网络异常：静默，不打扰启动流程。
    }
  }

  @override
  void dispose() {
    _shellFocus.dispose();
    super.dispose();
  }

  void _select(int index) {
    _shellFocus.requestFocus();
    setState(() {
      _index = index;
      _visited.add(index);
    });
  }

  bool _searchOpen = false;

  Future<void> _openSearch() async {
    if (_searchOpen) return;
    _searchOpen = true;
    try {
      await showGlobalSearch(
        context,
        modules: [
          for (final tab in _tabs)
            GlobalSearchModule(title: tab.title, icon: tab.icon),
        ],
        onModule: _select,
      );
    } finally {
      _searchOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        for (var i = 0; i < _tabs.length; i++)
          SingleActivator(
            [
              LogicalKeyboardKey.digit1,
              LogicalKeyboardKey.digit2,
              LogicalKeyboardKey.digit3,
              LogicalKeyboardKey.digit4,
              LogicalKeyboardKey.digit5,
              LogicalKeyboardKey.digit6,
              LogicalKeyboardKey.digit7,
              LogicalKeyboardKey.digit8,
            ][i],
            control: true,
          ): () =>
              _select(i),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openSearch,
      },
      child: Focus(
        focusNode: _shellFocus,
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
            final pages = <Widget>[
              for (var i = 0; i < _tabs.length; i++)
                _visited.contains(i) ? _tabs[i].page : const SizedBox.shrink(),
            ];

            final mobile = width < AppBreakpoints.railMin;
            return Scaffold(
              resizeToAvoidBottomInset: false,
              body: SafeArea(
                bottom: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!mobile) ...[
                      ShellSidebar(
                        mode: width >= AppBreakpoints.workspaceMin
                            ? SidebarMode.extended
                            : width >= AppBreakpoints.labeledMin
                            ? SidebarMode.labeled
                            : SidebarMode.icons,
                        // 最小窗口 900×600 时八个入口须完整可见。
                        showBrand: constraints.maxHeight >= 640,
                        items: [
                          for (final tab in _tabs)
                            (
                              title: tab.title,
                              icon: tab.icon,
                              selectedIcon: tab.selectedIcon,
                            ),
                        ],
                        selectedIndex: _index,
                        onSelected: _select,
                        onSearch: _openSearch,
                      ),
                      const VerticalDivider(width: 1),
                    ],
                    Expanded(
                      child: AppBreakpoints(
                        width: width,
                        child: IndexedStack(
                          index: _index,
                          sizing: StackFit.expand,
                          children: pages,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: mobile && !keyboardOpen
                  ? _BottomNavBar(
                      key: const ValueKey('bottom-nav'),
                      tabs: _tabs,
                      selectedIndex: _index,
                      onSelected: _select,
                      onSearch: _openSearch,
                    )
                  : null,
            );
          },
        ),
      ),
    );
  }
}

/// 手机底部导航：八个入口加搜索排成一行，左右滑动选择，选中项自动滚到可见处。
class _BottomNavBar extends StatefulWidget {
  const _BottomNavBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSearch,
  });

  final List<ShellTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;

  @override
  State<_BottomNavBar> createState() => _BottomNavBarState();
}

class _BottomNavBarState extends State<_BottomNavBar> {
  final _scroll = ScrollController();
  double _itemWidth = 0;

  @override
  void initState() {
    super.initState();
    // 键盘收起后导航栏会重建，需回到选中项所在位置。
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(jump: true));
  }

  @override
  void didUpdateWidget(_BottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 把选中项滚到中间，两侧的入口也能看到。
  void _reveal({bool jump = false}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final target =
        ((widget.selectedIndex + 0.5) * _itemWidth -
                position.viewportDimension / 2)
            .clamp(0.0, position.maxScrollExtent);
    if (jump) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = widget.tabs.length + 1;
    return Container(
      decoration: BoxDecoration(
        color: AppSurfaces.of(context).bar,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 一屏放不下时露出半个入口，提示还能往旁边滑。
              final fit = constraints.maxWidth / count;
              final visible = (constraints.maxWidth / 72).floor() - 0.5;
              _itemWidth = fit >= 72 ? fit : constraints.maxWidth / visible;
              return ListView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                itemExtent: _itemWidth,
                children: [
                  for (var i = 0; i < widget.tabs.length; i++)
                    _BottomNavItem(
                      title: widget.tabs[i].title,
                      icon: widget.tabs[i].icon,
                      selectedIcon: widget.tabs[i].selectedIcon,
                      selected: i == widget.selectedIndex,
                      onTap: () => widget.onSelected(i),
                    ),
                  _BottomNavItem(
                    key: const ValueKey('nav-search'),
                    title: '搜索',
                    icon: Icons.search,
                    selectedIcon: Icons.search,
                    selected: false,
                    onTap: widget.onSearch,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    super.key,
    required this.title,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.cardCorners,
      child: Semantics(
        selected: selected,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: AppTheme.navigationIndicatorPadding,
              decoration: BoxDecoration(
                color: selected ? scheme.primaryContainer : null,
                borderRadius: AppTheme.pillCorners,
              ),
              child: Icon(
                selected ? selectedIcon : icon,
                size: 22,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.tinyGap),
            Text(
              title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
