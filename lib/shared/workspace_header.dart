import 'package:flutter/material.dart';

/// A responsive page introduction shared by the eight workspaces.
class WorkspaceHeader extends StatelessWidget {
  const WorkspaceHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actions = const [],
    this.trailing,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> actions;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final introduction = Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: colors.onPrimaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          );
          final buttons = Wrap(spacing: 8, runSpacing: 8, children: actions);
          if (constraints.maxWidth < 760 || actions.isEmpty) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                introduction,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  buttons,
                ],
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: introduction),
              const SizedBox(width: 24),
              buttons,
            ],
          );
        },
      ),
    );
  }
}
