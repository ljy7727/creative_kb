// 灵感详情页（docs/02 B2）：原始/AI 双版本对比（宽屏左右、窄屏上下）、
// 转为提示词草稿 / 转为资料条目（路由参数带 fragmentId）、重新优化（换强度重跑）、
// 编辑原文与删除（无 Key 亦可手动维护，docs/02 B3）。
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/llm/json_extract.dart';
import '../../../core/router.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/formats.dart';
import '../../../shared/intensity_picker.dart';
import '../../../shared/markdown_style.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/tag_chip_list.dart';
import '../../../shared/theme.dart';
import '../models/fragment_models.dart';
import '../services/fragment_ai_invoker.dart';
import '../services/fragment_optimize_task.dart';
import '../services/fragments_controller.dart';
import 'fragment_ui.dart';

class FragmentDetailPage extends ConsumerWidget {
  const FragmentDetailPage({super.key, required this.fragmentId});

  final int fragmentId;

  /// 供路由表接线：从 RouteSettings.arguments 提取 fragmentId。
  static FragmentDetailPage fromSettings(RouteSettings settings) {
    final args = settings.arguments;
    final id = args is Map ? args[RouteArgs.fragmentId] : null;
    if (id is int) return FragmentDetailPage(fragmentId: id);
    throw ArgumentError('路由 ${settings.name} 缺少整型参数 ${RouteArgs.fragmentId}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 确保灵感优化任务已注册进全局队列（内部含未注入降级）。
    ref.watch(fragmentsTaskBridgeProvider);
    final asyncFragment = ref.watch(fragmentByIdProvider(fragmentId));
    final optimizing = ref
        .watch(fragmentsControllerProvider)
        .isOptimizing(fragmentId);
    final fragment = asyncFragment.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('灵感详情'),
        actionsPadding: const EdgeInsets.only(right: AppTheme.controlGap),
        actions: [
          if (fragment != null) ...[
            IconButton(
              tooltip: '编辑原文',
              // 整理过程中原文正被模型使用，改了也会被结果覆盖。
              onPressed: optimizing
                  ? null
                  : () => _edit(context, ref, fragment),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: '删除灵感',
              onPressed: () => _delete(context, ref, fragment),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: asyncFragment.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          icon: Icons.error_outline,
          title: '灵感加载失败',
          hint: '$error',
          actionLabel: '重试',
          onAction: () => ref.invalidate(fragmentByIdProvider(fragmentId)),
        ),
        data: (fragment) => fragment == null
            ? const EmptyState(icon: Icons.delete_outline, title: '灵感不存在或已删除')
            : _DetailBody(fragment: fragment, optimizing: optimizing),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Fragment fragment,
  ) async {
    final text = await showTextPrompt(
      context,
      title: '编辑原始记录',
      initial: fragment.rawText,
      multiline: true,
    );
    if (text == null || text.isEmpty || text == fragment.rawText) return;
    await ref
        .read(fragmentsControllerProvider.notifier)
        .updateRawText(fragment.id, text);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Fragment fragment,
  ) async {
    final confirmed = await confirmDanger(
      context,
      title: '删除这条灵感？',
      message: '由它拆分出来的灵感也会一起删除，无法恢复。',
    );
    if (!confirmed) return;
    await ref.read(fragmentsControllerProvider.notifier).delete(fragment.id);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.fragment, required this.optimizing});

  final Fragment fragment;
  final bool optimizing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    ref.listen<FragmentsViewState>(fragmentsControllerProvider, (
      previous,
      next,
    ) {
      final error = next.lastError;
      if (error != null && error != previous?.lastError) {
        showToast(context, error);
        ref.read(fragmentsControllerProvider.notifier).clearError();
      }
    });

    final presets = ref.watch(intensityPresetsProvider).value ?? const [];
    final aiContext = ref.watch(optimizeAiContextProvider);
    final aiReady = aiContext.value != null;
    final meta = FragmentAiMeta.tryDecode(fragment.aiMeta);
    final optimized = FragmentOptimizeItem.tryDecode(fragment.optimizedJson);
    final hasRun = fragment.status != FragmentStatus.raw;
    final tags = decodeStringList(fragment.tags);
    // 时间按秒入库，留几秒余量避免整理完成的瞬间被误判。
    final stale =
        optimized != null &&
        meta != null &&
        fragment.updatedAt.difference(meta.ts) > const Duration(seconds: 5);

    return PageBody(
      maxWidth: 1080,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                fragment.title.isEmpty
                    ? firstLine(fragment.rawText, fallback: '未命名灵感')
                    : fragment.title,
                style: theme.textTheme.titleLarge,
              ),
            ),
            ?fragmentStatusBadge(context, fragment, optimizing: optimizing),
          ],
        ),
        const SizedBox(height: AppTheme.smallGap),
        Text(
          '${fullTime(fragment.createdAt)} 记录，'
          '${fragment.source == FragmentSource.manual ? '手动录入' : 'AI 拆分'}',
          style: theme.textTheme.bodySmall,
        ),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: AppTheme.panelGap),
          TagChipList(tags: tags),
        ],
        const SizedBox(height: AppTheme.sectionGap),
        Wrap(
          spacing: AppTheme.controlGap,
          runSpacing: AppTheme.controlGap,
          children: [
            FilledButton.icon(
              onPressed: optimizing || !aiReady
                  ? null
                  : () => _optimize(context, ref, presets, hasRun: hasRun),
              icon: const Icon(Icons.auto_awesome),
              label: Text(hasRun ? '重新整理' : '用 AI 整理'),
            ),
            OutlinedButton.icon(
              onPressed: () => _open(context, RoutePaths.promptGenerate),
              icon: const Icon(Icons.auto_fix_high),
              label: const Text('转为提示词草稿'),
            ),
            OutlinedButton.icon(
              onPressed: () => _open(context, RoutePaths.kbIngest),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('转为资料条目'),
            ),
          ],
        ),
        if (!aiReady && !aiContext.isLoading) ...[
          const SizedBox(height: AppTheme.controlGap),
          Text(aiNotReadyHint, style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: AppTheme.gutter),
        LayoutBuilder(
          builder: (context, constraints) {
            final original = _Panel(
              title: '原始记录',
              child: SelectableText(
                fragment.rawText,
                style: theme.textTheme.bodyLarge,
              ),
            );
            final result = _Panel(
              title: 'AI 整理',
              child: _OptimizedContent(
                fragment: fragment,
                item: optimized,
                error: meta?.error,
                optimizing: optimizing,
                stale: stale,
                footer: meta == null || !hasRun
                    ? null
                    : '${meta.model.isEmpty ? '未知模型' : meta.model}，'
                          '思考强度：${intensityLabel(meta.presetCode, presets)}，'
                          '输入 ${meta.inputTokens} / 输出 ${meta.outputTokens} token，'
                          '${fullTime(meta.ts)}',
              ),
            );
            // 宽屏左右对比，窄屏上下堆叠（docs/01 第四节）。
            if (constraints.maxWidth < 760) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppTheme.panelGap,
                children: [original, result],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppTheme.sectionGap,
              children: [
                Expanded(child: original),
                Expanded(child: result),
              ],
            );
          },
        ),
      ],
    );
  }

  void _open(BuildContext context, String routeName) {
    Navigator.of(context)
        .pushNamed(routeName, arguments: {RouteArgs.fragmentId: fragment.id});
  }

  Future<void> _optimize(
    BuildContext context,
    WidgetRef ref,
    List<IntensityPreset> presets, {
    required bool hasRun,
  }) async {
    final current = ref.readIntensityCode(null);
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(hasRun ? '选择思考强度重新整理' : '选择思考强度'),
        children: [
          for (final preset in presets)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppTheme.gutter,
              ),
              title: Text(preset.name),
              trailing: preset.code == current ? const Text('默认') : null,
              onTap: () => Navigator.of(dialogContext).pop(preset.code),
            ),
        ],
      ),
    );
    if (code == null) return;
    await ref
        .read(fragmentsControllerProvider.notifier)
        .optimize(fragment.id, intensityCode: code);
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: AppTheme.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppTheme.controlGap),
          child,
        ],
      ),
    ),
  );
}

class _OptimizedContent extends StatelessWidget {
  const _OptimizedContent({
    required this.fragment,
    required this.item,
    required this.error,
    required this.optimizing,
    required this.stale,
    required this.footer,
  });

  final Fragment fragment;
  final FragmentOptimizeItem? item;
  final String? error;
  final bool optimizing;
  final bool stale;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = this.item;
    final background = item?.context ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppTheme.panelGap,
      children: [
        if (optimizing) ...[
          const LinearProgressIndicator(),
          Text('正在整理，完成后会自动显示。', style: theme.textTheme.bodySmall),
        ],
        if (!optimizing && fragment.status == FragmentStatus.failed)
          NoticeBar(
            '整理失败：${error ?? '原因未知'}。原文已保留，可以换个强度再试。',
            kind: NoticeKind.error,
          ),
        if (!optimizing && stale)
          const NoticeBar('原文在整理之后改过，下面的结果可能已过时。', kind: NoticeKind.warning),
        if (item != null) ...[
          if (background.isNotEmpty)
            Text('背景：$background', style: theme.textTheme.bodySmall),
          MarkdownBody(
            data: item.content,
            selectable: true,
            styleSheet: markdownStyle(theme)
                .copyWith(p: theme.textTheme.bodyLarge),
          ),
        ] else if (!optimizing && fragment.status != FragmentStatus.failed)
          Text('还没有整理过。', style: theme.textTheme.bodySmall),
        if (footer != null) Text(footer!, style: theme.textTheme.labelSmall),
      ],
    );
  }
}
