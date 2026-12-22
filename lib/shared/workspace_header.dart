import 'package:flutter/material.dart';

import 'breakpoints.dart';
import 'theme.dart';

/// 模块页头：标题 + 一句说明，右侧放主要操作。
class WorkspaceHeader extends StatelessWidget {
  const WorkspaceHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    this.count,
  });

  final String title;

  /// 说明文字只在桌面布局展示，小屏把空间留给内容。
  final String subtitle;
  final List<Widget> actions;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final desktop =
            AppBreakpoints.shellWidth(context, width) >=
            AppBreakpoints.workspaceMin;
        final stack = actions.length > 1 && width < 420;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    style: desktop
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.titleLarge,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: AppTheme.controlGap),
                  Text(count!, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
            if (desktop) ...[
              const SizedBox(height: AppTheme.smallGap),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        );
        final buttons = Wrap(
          alignment: WrapAlignment.end,
          spacing: AppTheme.controlGap,
          runSpacing: AppTheme.controlGap,
          children: actions,
        );
        final gutter = AppBreakpoints.gutter(context, width);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            gutter,
            desktop ? AppTheme.inset : AppTheme.panelGap,
            gutter,
            desktop ? AppTheme.sectionGap : AppTheme.controlGap,
          ),
          child: stack
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppTheme.controlGap,
                  children: [
                    heading,
                    Row(
                      spacing: AppTheme.controlGap,
                      children: [
                        for (final action in actions) Expanded(child: action),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: heading),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(width: AppTheme.controlGap),
                      buttons,
                    ],
                  ],
                ),
        );
      },
    );
  }
}
