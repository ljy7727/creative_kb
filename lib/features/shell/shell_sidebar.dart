import 'package:flutter/material.dart';

import '../../shared/record_tile.dart';
import '../../shared/theme.dart';

/// 侧栏的三种宽度：图标 + 文字横排、图标 + 小字竖排、纯图标。
enum SidebarMode {
  extended(216),
  labeled(76),
  icons(60);

  const SidebarMode(this.width);
  final double width;
}

typedef SidebarItem = ({String title, IconData icon, IconData selectedIcon});

/// 桌面侧栏：搜索入口 + 一级模块。最后一项（设置）沉底，与内容模块分开。
class ShellSidebar extends StatelessWidget {
  const ShellSidebar({
    super.key,
    required this.mode,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSearch,
    this.showBrand = true,
  });

  final SidebarMode mode;
  final List<SidebarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;

  /// 矮窗口省掉应用名，保证全部入口可见。
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final extended = mode == SidebarMode.extended;
    return Material(
      color: scheme.surfaceContainer,
      child: SizedBox(
        width: mode.width,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            primary: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: extended ? 10 : 6,
                    vertical: AppTheme.panelGap,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showBrand) _Brand(extended: extended),
                      _SearchButton(extended: extended, onTap: onSearch),
                      SizedBox(
                        height: showBrand
                            ? AppTheme.panelGap
                            : AppTheme.smallGap,
                      ),
                      for (var i = 0; i < items.length - 1; i++) _item(i),
                      const Spacer(),
                      _item(items.length - 1),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int index) {
    final item = items[index];
    final selected = index == selectedIndex;
    final icon = selected ? item.selectedIcon : item.icon;
    return Padding(
      key: ValueKey('nav-$index'),
      padding: const EdgeInsets.only(top: AppTheme.tinyGap),
      child: mode == SidebarMode.extended
          ? SideNavTile(
              label: item.title,
              icon: icon,
              selected: selected,
              onTap: () => onSelected(index),
            )
          : _CompactItem(
              title: item.title,
              icon: icon,
              selected: selected,
              labeled: mode == SidebarMode.labeled,
              onTap: () => onSelected(index),
            ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mark = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: AppTheme.controlCorners,
      ),
      child: Icon(
        Icons.auto_stories,
        size: 17,
        color: theme.colorScheme.onPrimary,
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        extended ? 6 : 0,
        AppTheme.smallGap,
        0,
        AppTheme.sectionGap,
      ),
      child: extended
          ? Row(
              children: [
                mark,
                const SizedBox(width: 10),
                Text('创作知识库', style: theme.textTheme.titleSmall),
              ],
            )
          : Center(child: mark),
    );
  }
}

class _CompactItem extends StatelessWidget {
  const _CompactItem({
    required this.title,
    required this.icon,
    required this.selected,
    required this.labeled,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final bool labeled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final tile = Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: AppTheme.controlCorners,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: labeled ? 50 : 44,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              if (labeled) ...[
                const SizedBox(height: AppTheme.tinyGap),
                Text(
                  title,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: labeled ? tile : Tooltip(message: title, child: tile),
    );
  }
}

/// 搜索入口：宽侧栏为搜索框样式按钮，窄侧栏为图标按钮。
class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.extended, required this.onTap});

  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (!extended) {
      return Center(
        child: IconButton(
          key: const ValueKey('sidebar-global-search'),
          tooltip: '全局搜索（Ctrl+K）',
          icon: const Icon(Icons.search),
          onPressed: onTap,
        ),
      );
    }
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppTheme.controlCorners,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('sidebar-global-search'),
        onTap: onTap,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(Icons.search, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '搜索全部内容',
                    maxLines: 1,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text('Ctrl K', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
