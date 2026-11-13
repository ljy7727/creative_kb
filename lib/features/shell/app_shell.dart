import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/update/update_dialog.dart';
import '../../features/books/pages/books_page.dart';
import '../../features/fragments/pages/fragments_page.dart';
import '../../features/kb/pages/kb_page.dart';
import '../../features/memos/pages/memos_page.dart';
import '../../features/passwords/pages/passwords_page.dart';
import '../../features/prompts/pages/prompts_page.dart';
import '../../features/search/pages/global_search_dialog.dart';
import '../../features/settings/pages/settings_page.dart';
import '../../features/settings/providers/settings_providers.dart';
import '../../features/usage/pages/usage_page.dart';

/// 一级入口定义（docs/01 第四节：灵感/提示词/资料库/用量/设置）。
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
    icon: Icons.menu_book_outlined,
    selectedIcon: Icons.menu_book,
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

/// 响应式导航壳（docs/01 第四节）：
/// 宽度 ≥900 → NavigationRail 带标签；700–899 → Rail 折叠纯图标；
/// <700 → 底部 NavigationBar。页面用 IndexedStack 保状态。
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  final Set<int> _visited = {0};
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

  void _select(int index) => setState(() {
    _index = index;
    _visited.add(index);
  });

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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final pages = <Widget>[
              for (var i = 0; i < _tabs.length; i++)
                _visited.contains(i) ? _tabs[i].page : const SizedBox.shrink(),
            ];

            if (width < 700) {
              return Scaffold(
                body: SafeArea(
                  bottom: false,
                  child: IndexedStack(index: _index, children: pages),
                ),
                bottomNavigationBar: _BottomNavBar(
                  key: const ValueKey('bottom-nav'),
                  tabs: _tabs,
                  selectedIndex: _index,
                  onSelected: _select,
                  onMore: _showMore,
                ),
              );
            }

            return Scaffold(
              body: SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    Container(
                      width: width >= 1100 ? 208 : null,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Theme.of(context).colorScheme.primaryContainer
                                .withValues(alpha: 0.35),
                            Theme.of(context).colorScheme.surface,
                          ],
                        ),
                      ),
                      child: Column(
                        children: [
                          if (width >= 1100)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                28,
                                16,
                                24,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.auto_stories,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '创作知识库',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ],
                              ),
                            ),
                          _SidebarSearchButton(
                            extended: width >= 1100,
                            onTap: _openSearch,
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              child: IntrinsicHeight(
                                child: NavigationRail(
                                  backgroundColor: Colors.transparent,
                                  extended: width >= 1100,
                                  selectedIndex: _index,
                                  onDestinationSelected: _select,
                                  // ≥900 图标+标签；700–899 折叠为纯图标。
                                  labelType: width >= 1100
                                      ? NavigationRailLabelType.none
                                      : width >= 900
                                      ? NavigationRailLabelType.all
                                      : NavigationRailLabelType.none,
                                  minWidth: 72,
                                  leading: width >= 1100
                                      ? null
                                      : const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Icon(
                                            Icons.auto_stories,
                                            size: 28,
                                          ),
                                        ),
                                  destinations: [
                                    for (final tab in _tabs)
                                      NavigationRailDestination(
                                        icon: Icon(tab.icon),
                                        selectedIcon: Icon(tab.selectedIcon),
                                        label: Text(tab.title),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (width >= 1100)
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                '本地优先 · 自由创作\nCtrl+K 搜索 · Ctrl+1–8 切换',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(
                      child: IndexedStack(index: _index, children: pages),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 窄屏底部导航（v0.7）：固定宽度入口 + 单行标签，整体可横向滑动，
/// 不再出现三字标签换行导致的图标错位。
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
          height: 62,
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
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: selected
                    ? scheme.secondaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                selected ? tab.selectedIcon : tab.icon,
                size: 22,
                color: selected
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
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

/// 侧栏搜索入口：宽屏为搜索框样式按钮，折叠侧栏为图标按钮。
class _SidebarSearchButton extends StatelessWidget {
  const _SidebarSearchButton({required this.extended, required this.onTap});

  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (!extended) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: IconButton(
          key: const ValueKey('sidebar-global-search'),
          tooltip: '全局搜索 (Ctrl+K)',
          icon: const Icon(Icons.search),
          onPressed: onTap,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Material(
        color: scheme.surface.withValues(alpha: 0.8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          key: const ValueKey('sidebar-global-search'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.search, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '搜索',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text('Ctrl K', style: theme.textTheme.labelSmall),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
