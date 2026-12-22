import 'package:flutter/material.dart';

import 'theme.dart';

/// 列表外观：分栏列表里的行贴边无框，单栏列表里的行是独立卡片。
class RecordListStyle extends InheritedWidget {
  const RecordListStyle({super.key, required this.flat, required super.child});

  final bool flat;

  static bool isFlat(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RecordListStyle>()?.flat ??
      false;

  @override
  bool updateShouldNotify(RecordListStyle oldWidget) => oldWidget.flat != flat;
}

/// 各模块列表共用的一行：标题、摘要、辅助信息，右侧可放状态或操作。
class RecordTile extends StatelessWidget {
  const RecordTile({
    super.key,
    required this.title,
    this.titleLines = 1,
    this.snippet = '',
    this.snippetLines = 2,
    this.meta = const [],
    this.tags = const [],
    this.badge,
    this.trailing,
    this.selected = false,
    this.onTap,
  });

  final String title;
  final int titleLines;
  final String snippet;
  final int snippetLines;

  /// 末行辅助信息，用「·」连接；空串自动略过。
  final List<String> meta;
  final List<String> tags;

  /// 标题右侧的状态徽章。
  final Widget? badge;

  /// 行尾操作（如更多菜单）。
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final flat = RecordListStyle.isFlat(context);
    final secondary = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final body = snippet.replaceAll(RegExp(r'\s+'), ' ').trim();
    final metaText = meta.where((item) => item.isNotEmpty).join(' · ');
    return Material(
      color: selected
          ? scheme.primaryContainer
          : flat
          ? Colors.transparent
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: flat ? AppTheme.controlCorners : AppTheme.cardCorners,
        side: flat ? BorderSide.none : BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        selected: selected,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              flat ? AppTheme.panelGap : AppTheme.sectionGap,
              flat ? 10 : AppTheme.panelGap,
              trailing != null
                  ? AppTheme.smallGap
                  : flat
                  ? AppTheme.panelGap
                  : AppTheme.sectionGap,
              flat ? 10 : AppTheme.panelGap,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              titleLines > 1
                                  ? title.replaceAll(RegExp(r'\s+'), ' ')
                                  : title,
                              maxLines: titleLines,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: selected
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: AppTheme.controlGap),
                            badge!,
                          ],
                        ],
                      ),
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: AppTheme.tinyGap),
                        Text(
                          body,
                          maxLines: snippetLines,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: secondary,
                          ),
                        ),
                      ],
                      if (metaText.isNotEmpty || tags.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: metaText),
                              if (metaText.isNotEmpty && tags.isNotEmpty)
                                const TextSpan(text: '　'),
                              TextSpan(
                                text: [
                                  for (final tag in tags)
                                    tag.startsWith('#') ? tag : '#$tag',
                                ].join(' '),
                                style: TextStyle(
                                  color: selected
                                      ? scheme.onPrimaryContainer
                                      : scheme.primary,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: selected ? scheme.onPrimaryContainer : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 小状态徽章：浅色底 + 同色文字。
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: AppTheme.pillCorners,
    ),
    child: Padding(
      padding: AppTheme.badgePadding,
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    ),
  );
}

/// 侧边筛选栏的一行：选中整行高亮，右侧显示数量。
class SideNavTile extends StatelessWidget {
  const SideNavTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
    this.indent = 0,
    this.leading,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final int? count;

  /// 树形缩进的像素值。
  final double indent;

  /// 自定义行首控件（如展开箭头），优先于 [icon]。
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: AppTheme.controlCorners,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: theme.listTileTheme.minTileHeight ?? 40,
            ),
            child: Padding(
              padding: EdgeInsets.only(left: 10 + indent, right: 10),
              child: Row(
                children: [
                  if (leading != null)
                    leading!
                  else if (icon != null) ...[
                    Icon(
                      icon,
                      size: 18,
                      color: selected ? color : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: selected ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: AppTheme.smallGap),
                    Text(
                      '$count',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: selected ? color : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 侧边栏分组小标题。
class SideNavHeading extends StatelessWidget {
  const SideNavHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, AppTheme.panelGap, 10, 6),
    child: Text(text, style: Theme.of(context).textTheme.labelSmall),
  );
}
