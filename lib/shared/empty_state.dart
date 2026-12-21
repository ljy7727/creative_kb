import 'package:flutter/material.dart';

import 'theme.dart';

/// 列表空态引导（v0.7 视觉）：色调图标底座 + 主文案 + 说明 + 可选操作。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: compact
                ? AppTheme.pagePadding
                : const EdgeInsets.all(AppTheme.gutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: compact ? 48 : 64,
                  height: compact ? 48 : 64,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(
                      compact ? AppTheme.radiusMedium : AppTheme.radiusLarge,
                    ),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Icon(
                    icon,
                    size: compact ? 22 : 30,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                SizedBox(
                  height: compact ? AppTheme.controlGap : AppTheme.sectionGap,
                ),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                if (hint != null) ...[
                  const SizedBox(height: AppTheme.controlGap),
                  Text(
                    hint!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.tertiaryTextColor(context),
                    ),
                  ),
                ],
                if (actionLabel != null) ...[
                  SizedBox(
                    height: compact ? AppTheme.panelGap : AppTheme.inset,
                  ),
                  FilledButton.tonal(
                    onPressed: onAction,
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
