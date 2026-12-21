import 'package:flutter/material.dart';

import 'breakpoints.dart';
import 'theme.dart';

class WorkspaceHeader extends StatelessWidget {
  const WorkspaceHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actions = const [],
    this.count,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> actions;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final desktop =
            AppBreakpoints.shellWidth(context, width) >=
            AppBreakpoints.workspaceMin;
        final margin = desktop
            ? AppTheme.gutter
            : width >= 600
            ? AppTheme.inset
            : AppTheme.sectionGap;
        final stack = actions.length > 1 && width < 540;
        final heading = Row(
          children: [
            if (width >= 360) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: AppTheme.controlCorners,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.controlGap),
                  child: Icon(icon, size: 20, color: colors.onPrimaryContainer),
                ),
              ),
              const SizedBox(width: AppTheme.panelGap),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (desktop)
                    Text(title, style: theme.textTheme.headlineSmall)
                  else
                    Tooltip(
                      message: subtitle,
                      child: Text(title, style: theme.textTheme.titleLarge),
                    ),
                  if (desktop)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            if (count != null)
              Text(
                count!,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        );
        final buttons = Wrap(
          spacing: AppTheme.controlGap,
          runSpacing: AppTheme.controlGap,
          children: actions,
        );
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: margin,
            vertical: desktop ? AppTheme.panelGap : AppTheme.controlGap,
          ),
          child: stack
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppTheme.controlGap,
                  children: [heading, buttons],
                )
              : Row(
                  children: [
                    Expanded(child: heading),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(width: AppTheme.controlGap),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: width * (desktop ? 0.55 : 0.52),
                        ),
                        child: buttons,
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}
