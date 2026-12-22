// 用量看板（docs/02 A5）：今日/累计 token、按模块占比、按模型柱状、最近 50 条明细。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/db/database.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_header.dart';
import '../providers/usage_providers.dart';
import '../widgets/usage_charts.dart';
import '../widgets/usage_detail_table.dart';

final _intFormat = NumberFormat('#,##0');

String _fmtCost(double value) {
  if (value == 0) return '0.00';
  if (value.abs() < 0.01) return value.toStringAsFixed(4);
  return value.toStringAsFixed(2);
}

class UsagePage extends ConsumerWidget {
  const UsagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(usageTotalsProvider);
    final recent = ref.watch(usageRecentProvider);

    void refresh() {
      ref.invalidate(usageTotalsProvider);
      ref.invalidate(usageRecentProvider);
    }

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppBreakpoints.maxContent,
          ),
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(
                child: WorkspaceHeader(
                  title: '用量统计',
                  subtitle: 'AI 调用花了多少 token 和费用，都记在这里。',
                ),
              ),
              SliverToBoxAdapter(
                child: totals.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) => EmptyState(
                    icon: Icons.error_outline,
                    title: '用量数据加载失败',
                    hint: '$error',
                    actionLabel: '重试',
                    onAction: refresh,
                  ),
                  data: (data) {
                    final entries =
                        recent.asData?.value ?? const <UsageLogEntry>[];
                    if (data.totalTokens == 0 &&
                        !recent.isLoading &&
                        !recent.hasError &&
                        entries.isEmpty) {
                      return const EmptyState(
                        icon: Icons.insights_outlined,
                        title: '暂无用量记录',
                        hint: '用过 AI 功能后，这里会显示用量和费用。',
                      );
                    }
                    return Padding(
                      padding: AppTheme.scrollPadding(context).copyWith(
                        left: AppBreakpoints.gutter(
                          context,
                          MediaQuery.sizeOf(context).width,
                        ),
                        right: AppBreakpoints.gutter(
                          context,
                          MediaQuery.sizeOf(context).width,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SummaryCards(totals: data),
                          const SizedBox(height: AppTheme.sectionGap),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final modules = _SectionCard(
                                title: '各功能的输出 token',
                                child: UsageBreakdown(
                                  data: data.outputByModule,
                                  labelOf: moduleLabel,
                                ),
                              );
                              final models = _SectionCard(
                                title: '各模型的输出 token',
                                child: UsageBreakdown(data: data.outputByModel),
                              );
                              if (AppBreakpoints.hasSidePanel(
                                context,
                                constraints.maxWidth,
                              )) {
                                // 两张卡片等高。
                                return IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: modules),
                                      const SizedBox(
                                        width: AppTheme.sectionGap,
                                      ),
                                      Expanded(child: models),
                                    ],
                                  ),
                                );
                              }
                              return Column(
                                children: [
                                  modules,
                                  const SizedBox(height: AppTheme.sectionGap),
                                  models,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: AppTheme.sectionGap),
                          _SectionCard(
                            title: '最近明细',
                            child: recent.when(
                              loading: () => const Padding(
                                padding: EdgeInsets.all(AppTheme.gutter),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                              error: (error, _) => EmptyState(
                                icon: Icons.error_outline,
                                title: '用量明细加载失败',
                                hint: '$error',
                                actionLabel: '重试明细',
                                onAction: () =>
                                    ref.invalidate(usageRecentProvider),
                              ),
                              data: (entries) =>
                                  UsageDetailTable(entries: entries),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: AppTheme.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppTheme.panelGap),
            child,
          ],
        ),
      ),
    );
  }
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.totals});

  final UsageTotals totals;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _statCard(
        context,
        icon: Icons.today_outlined,
        title: '今日用量（token）',
        value: _intFormat.format(totals.todayTotal),
        subtitle:
            '输入 ${_intFormat.format(totals.todayInput)}'
            ' · 输出 ${_intFormat.format(totals.todayOutput)}',
      ),
      _statCard(
        context,
        icon: Icons.layers_outlined,
        title: '累计用量（token）',
        value: _intFormat.format(totals.totalTokens),
        subtitle:
            '输入 ${_intFormat.format(totals.totalInput)}'
            ' · 输出 ${_intFormat.format(totals.totalOutput)}',
      ),
      _statCard(
        context,
        icon: Icons.payments_outlined,
        title: '累计费用（估算）',
        value: '¥${_fmtCost(totals.totalCost)}',
        subtitle: '今日 ¥${_fmtCost(totals.todayCost)}',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (AppBreakpoints.hasSidePanel(context, constraints.maxWidth)) {
          // 滚动内容内高度无界，Row 不能用 stretch。
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: AppTheme.panelGap),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: AppTheme.panelGap),
              cards[i],
            ],
          ],
        );
      },
    );
  }

  Widget _statCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: AppTheme.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: AppTheme.controlGap),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.panelGap),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppTheme.smallGap),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
