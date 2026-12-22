import 'package:flutter/material.dart';

import 'theme.dart';

/// 标签组：超过 [maxVisible] 折叠为「+N」。[onTagTap] 为 null 时只读展示。
class TagChipList extends StatelessWidget {
  const TagChipList({
    super.key,
    required this.tags,
    this.maxVisible = 12,
    this.onTagTap,
  });

  final List<String> tags;
  final int maxVisible;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    final hidden = tags.length - maxVisible;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in tags.take(maxVisible))
          _TagPill(tag, onTap: onTagTap == null ? null : () => onTagTap!(tag)),
        if (hidden > 0)
          Tooltip(
            message: tags.skip(maxVisible).join('　'),
            child: _TagPill('+$hidden'),
          ),
      ],
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill(this.label, {this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}
