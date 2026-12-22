// 用量分布：横向条形列表，按数值从大到小。
// 名称、数量、占比都直接写在行里，不需要图例，也不引第三方图表库。
import 'package:flutter/material.dart';

import '../../../shared/formats.dart';
import '../../../shared/theme.dart';

class UsageBreakdown extends StatelessWidget {
  const UsageBreakdown({
    super.key,
    required this.data,
    this.labelOf = _identity,
    this.maxRows = 6,
  });

  /// 标识 → 输出 token 合计。
  final Map<String, int> data;
  final String Function(String key) labelOf;

  /// 超出的行合并成「其他 N 项」。
  final int maxRows;

  static String _identity(String key) => key;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = _rows();
    if (rows.isEmpty) {
      return SizedBox(
        height: 72,
        child: Center(child: Text('暂无数据', style: theme.textTheme.bodySmall)),
      );
    }
    final total = rows.fold<int>(0, (sum, row) => sum + row.$2);
    final longest = rows.fold<int>(0, (max, r) => r.$2 > max ? r.$2 : max);
    return Column(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: AppTheme.controlGap),
                    Text(
                      '${compactNumber(value)} · '
                      '${(value / total * 100).toStringAsFixed(1)}%',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: value / longest,
                    minHeight: 6,
                    borderRadius: AppTheme.pillCorners,
                    color: scheme.primary,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<(String, int)> _rows() {
    final entries = data.entries.where((entry) => entry.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final rest = entries.skip(maxRows);
    return [
      for (final entry in entries.take(maxRows))
        (labelOf(entry.key), entry.value),
      if (rest.isNotEmpty)
        (
          '其他 ${rest.length} 项',
          rest.fold<int>(0, (sum, entry) => sum + entry.value),
        ),
    ];
  }
}
