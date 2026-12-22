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

  void _showMore() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: AppTheme.popupPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                key: const ValueKey('more-global-search'),
                leading: const Icon(Icons.search),
                title: const Text('全局搜索'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openSearch();
                },
              ),
              const Divider(),
              for (var i = 3; i < _tabs.length; i++)
                ListTile(
                  leading: Icon(_tabs[i].icon),
                  title: Text(_tabs[i].title),
                  selected: i == _index,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _select(i);
                  },
                ),
            ],
          ),
        ),
      ),
    );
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
                      onMore: _showMore,
                    )
                  : null,
            );
          },
        ),
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    required this.onMore,
  });

  final List<ShellTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: _BottomNavItem(
                    tab: tabs[i],
                    selected: i == selectedIndex,
                    onTap: () => onSelected(i),
                  ),
                ),
              Expanded(
                child: _BottomNavItem(
                  tab: ShellTab(
                    title: selectedIndex >= 3
                        ? tabs[selectedIndex].title
                        : '更多',
                    icon: Icons.grid_view_outlined,
                    selectedIcon: Icons.grid_view_rounded,
                    page: const SizedBox.shrink(),
                  ),
                  selected: selectedIndex >= 3,
                  onTap: onMore,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final ShellTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.cardCorners,
      child: SizedBox(
        width: 76,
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
                selected ? tab.selectedIcon : tab.icon,
                size: 22,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.tinyGap),
            Text(
              tab.title,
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
