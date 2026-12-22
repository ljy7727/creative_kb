// 模块B 灵感碎片首页（docs/02 B1/B2/B3）：
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ProviderException（watch 错误态 provider 时的包装异常）在 misc 导出中。
import 'package:flutter_riverpod/misc.dart';

import '../../../core/llm/json_extract.dart';
import '../../../core/router.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/formats.dart';
import '../../../shared/intensity_picker.dart';
import '../../../shared/record_tile.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../../../shared/workspace_header.dart';
import '../services/fragment_ai_invoker.dart';
import '../services/fragment_optimize_task.dart';
import '../services/fragments_controller.dart';
import 'fragment_ui.dart';

class FragmentsPage extends ConsumerStatefulWidget {
  const FragmentsPage({super.key});

  @override
  ConsumerState<FragmentsPage> createState() => _FragmentsPageState();
}

class _FragmentsPageState extends ConsumerState<FragmentsPage> {
  final _textController = TextEditingController();
  final _tagsController = TextEditingController();
  final _searchController = TextEditingController();
  bool _useAi = true;
  String? _intensityCode;
  bool _showOptions = false;
  bool _ocrBusy = false;
  bool _submitting = false;
  static const _ocrMimeByExt = <String, String>{
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'bmp': 'image/bmp',
  };

  @override
  void dispose() {
    _textController.dispose();
    _tagsController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// 解析标签快输：逗号/分号/空白分隔。
  List<String> _parseTags(String input) => input
      .split(RegExp(r'[,，;；\s]+'))
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  Future<void> _submit() async {
    if (_submitting) return;
    _submitting = true;
    try {
      await _submitOnce();
    } finally {
      _submitting = false;
    }
  }

  Future<void> _submitOnce() async {
    final view = ref.read(fragmentsControllerProvider);
    if (!view.dbReady) return;
    final notifier = ref.read(fragmentsControllerProvider.notifier);
    // AI 不可用时即使复选框残留勾选也只做手动保存（复选框此时应已置灰）。
    final aiContext = ref.read(optimizeAiContextProvider);
    final useAi = _useAi && aiContext.hasValue && aiContext.value != null;

    final saved = await notifier.submit(
      text: _textController.text,
      useAi: useAi,
      intensityCode: ref.readIntensityCode(_intensityCode),
      tags: _parseTags(_tagsController.text),
    );
    if (saved && mounted) {
      _textController.clear();
      _tagsController.clear();
      showToast(context, useAi ? '已保存，AI 正在整理' : '灵感已保存');
    }
  }

  /// 图片 OCR：选图 → 视觉模型识别 → 文字追加到输入框（再走常规保存/优化）。
  Future<void> _ocrImage() async {
    if (_ocrBusy) return;
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;
      setState(() => _ocrBusy = true);
      final bytes = await file.xFile.readAsBytes();
      final ext = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : 'jpg';
      final result = await ref
          .read(visionOcrServiceProvider)
          .recognize(bytes, mimeType: _ocrMimeByExt[ext] ?? 'image/jpeg');
      if (!mounted) return;
      final existing = _textController.text.trimRight();
      final merged = existing.isEmpty
          ? result.text
          : '$existing\n${result.text}';
      _textController.text = merged;
      _textController.selection = TextSelection.collapsed(
        offset: merged.length,
      );
      showToast(context, '已识别并填入文字（${result.model}）');
    } catch (e) {
      if (!mounted) return;
      showToast(context, '$e');
    } finally {
      if (mounted) setState(() => _ocrBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 确保灵感优化任务已注册进全局队列（内部含未注入降级）。
    ref.watch(fragmentsTaskBridgeProvider);
    final view = ref.watch(fragmentsControllerProvider);
    final aiContext = ref.watch(optimizeAiContextProvider);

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

    final aiDisabledReason = _aiDisabledReason(aiContext);
    final visible = filterFragments(view.fragments, view.filter);
    final allTags = collectTags(view.fragments);
    final notifier = ref.read(fragmentsControllerProvider.notifier);
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final side = AppBreakpoints.hasSidePanel(context, width);
          final mobile =
              AppBreakpoints.shellWidth(context, width) <
              AppBreakpoints.railMin;
          final header = WorkspaceHeader(
            title: '灵感',
            subtitle: '先捕捉，再打磨。让一闪而过的想法成为创作起点。',
            count: '${view.fragments.length} 条',
          );
          final editor = _EntryCard(
            textController: _textController,
            tagsController: _tagsController,
            useAi: _useAi,
            onUseAiChanged: (value) => setState(() => _useAi = value),
            aiEnabled: aiDisabledReason == null,
            aiDisabledReason: aiDisabledReason,
            intensity: _intensityCode,
            onIntensityChanged: (code) => setState(() => _intensityCode = code),
            onSubmit: _submit,
            onOcr: _ocrBusy ? null : _ocrImage,
            ocrBusy: _ocrBusy,
            mobile: mobile,
            side: side,
            showOptions: _showOptions,
            onToggleOptions: () => setState(() => _showOptions = !_showOptions),
          );
          final filters = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommandSearchField(
                controller: _searchController,
                hintText: '搜索标题或原文',
                onChanged: notifier.setKeyword,
              ),
              if (allTags.isNotEmpty) ...[
                const SizedBox(height: AppTheme.controlGap),
                FilterChipRow(
                  children: [
                    ChoiceChip(
                      label: const Text('全部'),
                      selected: view.filter.tag == null,
                      onSelected: (_) => notifier.setTagFilter(null),
                    ),
                    for (final tag in allTags)
                      ChoiceChip(
                        label: Text(tag),
                        selected: view.filter.tag == tag,
                        onSelected: (selected) =>
                            notifier.setTagFilter(selected ? tag : null),
                      ),
                  ],
                ),
              ],
            ],
          );
          final list = CustomScrollView(
            primary: false,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (!side) ...[
                SliverToBoxAdapter(child: header),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.sectionGap,
                  ),
                  sliver: SliverToBoxAdapter(child: editor),
                ),
              ],
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppTheme.sectionGap,
                  side ? 0 : AppTheme.controlGap,
                  side ? AppTheme.gutter : AppTheme.sectionGap,
                  AppTheme.controlGap,
                ),
                sliver: SliverToBoxAdapter(child: filters),
              ),
              if (!view.dbReady || visible.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: !view.dbReady
                      ? const EmptyState(
                          icon: Icons.storage_outlined,
                          title: '数据库未初始化',
                          hint: '请从应用主入口启动后再使用灵感碎片。',
                        )
                      : view.fragments.isEmpty
                      ? const EmptyState(
                          icon: Icons.lightbulb_outline,
                          title: '还没有灵感记录',
                          hint: '随手记下第一条灵感，AI 可以帮你纠错、提炼并打标签。',
                        )
                      : EmptyState(
                          icon: Icons.search_off,
                          title: '没有符合筛选条件的灵感',
                          hint: '试试清除标签筛选或更换关键词。',
                          actionLabel: '清除筛选',
                          onAction: () {
                            _searchController.clear();
                            notifier.setKeyword('');
                            notifier.setTagFilter(null);
                          },
                        ),
                )
              else
                SliverPadding(
                  padding: AppTheme.listPadding.copyWith(
                    right: side ? AppTheme.gutter : null,
                    bottom:
                        AppTheme.gutter +
                        MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  sliver: SliverList.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppTheme.controlGap),
                    itemBuilder: (context, index) {
                      final fragment = visible[index];
                      final untitled = fragment.title.isEmpty;
                      return RecordTile(
                        title: untitled ? fragment.rawText : fragment.title,
                        titleLines: untitled ? 2 : 1,
                        snippet: untitled ? '' : fragment.rawText,
                        meta: [friendlyTime(fragment.createdAt)],
                        tags: decodeStringList(fragment.tags),
                        badge: fragmentStatusBadge(
                          context,
                          fragment,
                          optimizing: view.isOptimizing(fragment.id),
                        ),
                        onTap: () => _openDetail(fragment.id),
                      );
                    },
                  ),
                ),
            ],
          );
          if (!side) return list;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppBreakpoints.maxContent,
              ),
              child: Column(
                children: [
                  header,
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: AppTheme.gutter),
                          child: SizedBox(
                            width:
                                AppBreakpoints.shellWidth(context, width) >=
                                    AppBreakpoints.workspaceMin
                                ? 380
                                : 320,
                            child: SingleChildScrollView(
                              primary: false,
                              padding: EdgeInsets.only(
                                bottom:
                                    AppTheme.gutter +
                                    MediaQuery.viewInsetsOf(context).bottom,
                              ),
                              child: editor,
                            ),
                          ),
                        ),
                        Expanded(child: list),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openDetail(int fragmentId) {
    Navigator.of(context).pushNamed(
      RoutePaths.fragmentDetail,
      arguments: {RouteArgs.fragmentId: fragmentId},
    );
  }

  String? _aiDisabledReason(AsyncValue<OptimizeAiContext?> aiContext) {
    return aiContext.when(
      data: (context) => context == null ? aiNotReadyHint : null,
      loading: () => 'AI 配置加载中…',
      error: (error, _) {
        // 数据库未注入时 AsyncError 里是 ProviderException 包装，剥壳归类。
        var cause = error;
        if (cause is ProviderException) cause = cause.exception;
        if (cause is UnimplementedError) return '数据库未初始化，AI 不可用';
        return 'AI 暂不可用：$cause';
      },
    );
  }
}

/// 录入卡片（docs/02 B1）。
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.textController,
    required this.tagsController,
    required this.useAi,
    required this.onUseAiChanged,
    required this.aiEnabled,
    required this.aiDisabledReason,
    required this.intensity,
    required this.onIntensityChanged,
    required this.onSubmit,
    required this.onOcr,
    required this.mobile,
    required this.side,
    required this.showOptions,
    required this.onToggleOptions,
    this.ocrBusy = false,
  });

  final TextEditingController textController;
  final TextEditingController tagsController;
  final bool useAi;
  final ValueChanged<bool> onUseAiChanged;
  final bool aiEnabled;
  final String? aiDisabledReason;
  final String? intensity;
  final ValueChanged<String> onIntensityChanged;
  final VoidCallback onSubmit;

  /// 图片 OCR（识别后把文字追加进输入框）；null = 进行中禁用。
  final VoidCallback? onOcr;
  final bool ocrBusy;
  final bool mobile;
  final bool side;

  /// 手机上标签与 AI 选项默认收起，把空间留给列表。
  final bool showOptions;
  final VoidCallback onToggleOptions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ocrIcon = ocrBusy
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.image_search);
    final save = FilledButton(onPressed: onSubmit, child: const Text('保存灵感'));
    final aiOn = aiEnabled && useAi;
    final options = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppTheme.panelGap,
      children: [
        TextField(
          controller: tagsController,
          decoration: const InputDecoration(hintText: '标签，用逗号或空格隔开（可不填）'),
        ),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: AppTheme.controlCorners,
                onTap: aiEnabled ? () => onUseAiChanged(!useAi) : null,
                child: Row(
                  children: [
                    Checkbox(
                      value: aiOn,
                      onChanged: aiEnabled
                          ? (value) => onUseAiChanged(value ?? false)
                          : null,
                    ),
                    const SizedBox(width: AppTheme.smallGap),
                    Flexible(
                      child: Text(
                        '保存后用 AI 整理',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: aiEnabled ? null : theme.disabledColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (aiOn)
              IntensityDropdown(
                value: intensity,
                onChanged: onIntensityChanged,
                width: 132,
              ),
          ],
        ),
        if (aiDisabledReason != null)
          Text(aiDisabledReason!, style: theme.textTheme.bodySmall),
      ],
    );
    return Card(
      child: Padding(
        padding: mobile
            ? const EdgeInsets.all(AppTheme.panelGap)
            : AppTheme.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppTheme.panelGap,
          children: [
            CallbackShortcuts(
              bindings: {
                // Enter 换行保持默认行为，Ctrl+Enter 提交（docs/02 B1）。
                const SingleActivator(LogicalKeyboardKey.enter, control: true):
                    onSubmit,
                const SingleActivator(
                  LogicalKeyboardKey.numpadEnter,
                  control: true,
                ): onSubmit,
              },
              child: TextField(
                controller: textController,
                minLines: mobile
                    ? 2
                    : side
                    ? 10
                    : 3,
                maxLines: side ? 18 : 6,
                keyboardType: TextInputType.multiline,
                style: theme.textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: mobile
                      ? '随手记下灵感…'
                      : '随手记下灵感，Enter 换行，Ctrl+Enter 保存',
                  hintMaxLines: 2,
                ),
              ),
            ),
            if (!mobile || showOptions) options,
            Row(
              children: [
                if (mobile) ...[
                  IconButton.outlined(
                    tooltip: '识别图片文字',
                    onPressed: onOcr,
                    icon: ocrIcon,
                  ),
                  const SizedBox(width: AppTheme.controlGap),
                  IconButton.outlined(
                    tooltip: '标签与 AI 选项',
                    isSelected: showOptions,
                    onPressed: onToggleOptions,
                    icon: const Icon(Icons.tune),
                  ),
                ] else
                  OutlinedButton.icon(
                    onPressed: onOcr,
                    icon: ocrIcon,
                    label: Text(ocrBusy ? '识别中…' : '识别图片文字'),
                  ),
                const Spacer(),
                save,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
