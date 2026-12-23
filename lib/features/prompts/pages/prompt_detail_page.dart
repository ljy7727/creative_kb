import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/router.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/formats.dart';
import '../../../shared/intensity_picker.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../models/prompt_models.dart';
import '../providers/prompts_providers.dart';
import '../services/prompt_ai_contracts.dart';
import '../services/prompt_variables.dart';
import '../widgets/variable_fill_dialog.dart';
import 'prompt_edit_page.dart';
import 'prompt_optimize_page.dart';

/// 提示词详情：正文、变量面板（填值复制/提取）、版本历史与一键回滚、编辑、定向优化入口。
class PromptDetailPage extends StatelessWidget {
  const PromptDetailPage({super.key, required this.promptId});

  final int promptId;

  /// 供路由表接线（RoutePaths.promptDetail）：参数取 RouteArgs.promptId。
  static PromptDetailPage fromRouteSettings(RouteSettings settings) {
    final args = settings.arguments;
    final id = args is Map ? args[RouteArgs.promptId] : null;
    return PromptDetailPage(promptId: id is int ? id : 0);
  }

  @override
  Widget build(BuildContext context) => PromptDetailView(promptId: promptId);
}

Future<bool> deletePromptWithConfirmation(
  BuildContext context,
  WidgetRef ref,
  Prompt prompt,
) async {
  final repository = ref.read(promptRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await confirmDanger(
    context,
    title: '删除提示词？',
    message: '「${prompt.title}」和它的全部历史版本都会删除，无法恢复。',
  );
  if (!confirmed) return false;
  await repository.remove(prompt.id);
  if (messenger.mounted) {
    messenger.showSnackBar(const SnackBar(content: Text('已删除')));
  }
  return true;
}

class PromptDetailView extends ConsumerWidget {
  const PromptDetailView({super.key, required this.promptId, this.onClose});

  final int promptId;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(promptDetailProvider(promptId))
        .when(
          loading: () => WorkspaceDetail(
            title: '提示词详情',
            onClose: onClose,
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => WorkspaceDetail(
            title: '提示词详情',
            onClose: onClose,
            body: Center(child: Text('加载失败：$error')),
          ),
          data: (prompt) => prompt == null
              ? WorkspaceDetail(
                  title: '提示词详情',
                  onClose: onClose,
                  body: const EmptyState(
                    icon: Icons.search_off,
                    title: '提示词不存在或已删除',
                  ),
                )
              : _buildContent(context, ref, prompt),
        );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, Prompt prompt) {
    final theme = Theme.of(context);
    final versionsAsync = ref.watch(promptVersionsProvider(prompt.id));
    final aiReady = ref.watch(promptAiReadyProvider).value ?? false;
    final variables = resolveVariables(
      variablesJson: prompt.variables,
      body: prompt.body,
    );
    final category = (prompt.category == null || prompt.category!.isEmpty)
        ? null
        : prompt.category;

    final versions = versionsAsync.value ?? const <PromptVersion>[];

    final body = PageBody(
      maxWidth: 820,
      children: [
        Text(
          [
            prompt.type.label,
            ?category,
            if (versions.isNotEmpty) '第 ${versions.length} 版',
          ].join(' · '),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppTheme.panelGap),
        Wrap(
          spacing: AppTheme.controlGap,
          runSpacing: AppTheme.controlGap,
          children: [
            FilledButton.icon(
              onPressed: () => variables.isEmpty
                  ? _copyBody(context, prompt)
                  : showDialog<void>(
                      context: context,
                      builder: (_) => VariableFillDialog(
                        body: prompt.body,
                        variables: variables,
                      ),
                    ),
              icon: const Icon(Icons.copy_outlined),
              label: Text(variables.isEmpty ? '复制正文' : '填变量并复制'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(
                    name: RoutePaths.promptOptimize,
                  ),
                  builder: (_) => PromptOptimizePage(promptId: prompt.id),
                ),
              ),
              icon: const Icon(Icons.auto_fix_high),
              label: const Text('AI 改写'),
            ),
            Tooltip(
              message: aiReady
                  ? '让 AI 找出可替换的内容，标成变量'
                  : '先到「设置 → DeepSeek」填写 API Key',
              child: OutlinedButton.icon(
                onPressed: aiReady
                    ? () => _extractVariables(context, ref, prompt)
                    : null,
                icon: const Icon(Icons.data_object),
                label: const Text('提取变量'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.gutter),
        PageSection(
          title: '正文',
          child: _BodyBox(text: prompt.body),
        ),
        PageSection(
          title: '变量（${variables.length}）',
          child: variables.isEmpty
              ? Text(
                  '没有变量。把正文里会变的内容写成 {{变量名}}，复制时就能逐个填写。',
                  style: theme.textTheme.bodySmall,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppTheme.controlGap,
                  children: [
                    for (final variable in variables)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '{{${variable.name}}}',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            if (variable.desc.isNotEmpty)
                              TextSpan(text: '　${variable.desc}'),
                          ],
                        ),
                        style: theme.textTheme.bodyMedium,
                      ),
                  ],
                ),
        ),
        PageSection(
          title: '版本历史',
          child: versionsAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) =>
                NoticeBar('版本加载失败：$error', kind: NoticeKind.error),
            data: (versions) => Column(
              children: [
                for (final (index, version) in versions.indexed)
                  _VersionTile(
                    version: version,
                    number: versions.length - index,
                    isCurrent: version.id == prompt.currentVersionId,
                    onView: () =>
                        _showVersion(context, version, versions.length - index),
                    onRollback: () => _rollback(
                      context,
                      ref,
                      prompt,
                      version,
                      versions.length - index,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    return WorkspaceDetail(
      title: prompt.title,
      onClose: onClose,
      body: body,
      actions: [
        IconButton(
          tooltip: '编辑',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PromptEditPage(prompt: prompt),
            ),
          ),
        ),
        IconButton(
          tooltip: '删除',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final removed = await deletePromptWithConfirmation(
              context,
              ref,
              prompt,
            );
            if (!removed || !context.mounted) return;
            if (onClose != null) {
              onClose!();
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ],
    );
  }

  Future<void> _copyBody(BuildContext context, Prompt prompt) async {
    await Clipboard.setData(ClipboardData(text: prompt.body));
    if (context.mounted) showToast(context, '已复制正文');
  }

  Future<void> _extractVariables(
    BuildContext context,
    WidgetRef ref,
    Prompt prompt,
  ) async {
    final repository = ref.read(promptRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<VariablesExtractResult>(
      context: context,
      builder: (_) => _ExtractVariablesDialog(body: prompt.body),
    );
    if (result == null) return;
    await repository.saveNewVersion(
      promptId: prompt.id,
      body: result.annotatedBody,
      note: '变量提取（${result.variables.length} 个）',
      variables: result.variables,
    );
    messenger.showSnackBar(
      SnackBar(content: Text('已标注 ${result.variables.length} 个变量并保存为新版本')),
    );
  }

  void _showVersion(BuildContext context, PromptVersion version, int number) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('第 $number 版'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(child: SelectableText(version.body)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 回滚 = 目标版本内容落为新版本（历史全保留），指针前移（docs/02 模块C）。
  Future<void> _rollback(
    BuildContext context,
    WidgetRef ref,
    Prompt prompt,
    PromptVersion version,
    int number,
  ) async {
    final repository = ref.read(promptRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('回滚版本'),
        content: Text('会把第 $number 版的内容存成最新一版，现在的内容仍留在历史里。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('回滚'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await repository.rollbackToVersion(
      promptId: prompt.id,
      versionId: version.id,
    );
    messenger.showSnackBar(SnackBar(content: Text('已回滚到第 $number 版')));
  }
}

class _BodyBox extends StatelessWidget {
  const _BodyBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: AppTheme.pagePadding,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: AppTheme.cardCorners,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: SelectableText(text, style: theme.textTheme.bodyLarge),
    );
  }
}

class _VersionTile extends StatelessWidget {
  const _VersionTile({
    required this.version,
    required this.number,
    required this.isCurrent,
    required this.onView,
    required this.onRollback,
  });

  final PromptVersion version;
  final int number;
  final bool isCurrent;
  final VoidCallback onView;
  final VoidCallback onRollback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.controlGap),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '第 $number 版${isCurrent ? '（当前）' : ''}　${friendlyTime(version.createdAt)}',
                  style: theme.textTheme.labelMedium,
                ),
                Text(
                  version.note ?? version.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onView, child: const Text('查看')),
          if (!isCurrent)
            TextButton(onPressed: onRollback, child: const Text('回滚')),
        ],
      ),
    );
  }
}

/// 变量提取：选强度 → AI 分析 → 返回结果（标注落库由详情页完成）。
class _ExtractVariablesDialog extends ConsumerStatefulWidget {
  const _ExtractVariablesDialog({required this.body});

  final String body;

  @override
  ConsumerState<_ExtractVariablesDialog> createState() =>
      _ExtractVariablesDialogState();
}

class _ExtractVariablesDialogState
    extends ConsumerState<_ExtractVariablesDialog> {
  String? _intensityCode;
  bool _busy = false;
  String? _error;

  Future<void> _run() async {
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // invoker 未接线时在此抛 UnimplementedError，同样落入下方用户可见错误。
      final result = await ref
          .read(promptAiServiceProvider)
          .extractVariables(
            body: widget.body,
            intensityCode: ref.readIntensityCode(_intensityCode),
          );
      if (!mounted) return; // 对话框已被关闭，别把下层页面弹掉
      navigator.pop(result);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = error is PromptAiException ? error.message : 'AI 调用失败：$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('提取变量'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('AI 会找出正文里可替换的内容，标成 {{变量名}}，存为新版本。'),
            const SizedBox(height: AppTheme.panelGap),
            IntensityDropdown(
              value: _intensityCode,
              enabled: !_busy,
              onChanged: (code) => setState(() => _intensityCode = code),
            ),
            if (_busy) ...[
              const SizedBox(height: AppTheme.panelGap),
              const LinearProgressIndicator(),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppTheme.panelGap),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _run,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('开始提取'),
        ),
      ],
    );
  }
}
