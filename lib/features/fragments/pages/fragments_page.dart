// 模块B 灵感碎片首页（docs/02 B1/B2/B3）：
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ProviderException（watch 错误态 provider 时的包装异常）在 misc 导出中。
import 'package:flutter_riverpod/misc.dart';
import 'package:intl/intl.dart';

import '../../../core/db/database.dart';
import '../../../core/router.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/tag_chip_list.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../../../shared/workspace_header.dart';
import '../models/fragment_models.dart';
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

  /// 当前生效强度：用户选择 > 全局默认 > 第一项 > standard。
  String _resolveIntensity(List<IntensityPreset> presets, String defaultCode) {
    final codes = presets.map((p) => p.code).toSet();
    final chosen = _intensityCode;
    if (chosen != null && codes.contains(chosen)) return chosen;
    if (codes.contains(defaultCode)) return defaultCode;
    if (presets.isNotEmpty) return presets.first.code;
    return 'standard';
  }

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
    final presets = ref.read(intensityPresetsProvider).value ?? const [];
    final defaultCode = ref.read(defaultIntensityProvider).value ?? 'standard';
    // AI 不可用时即使复选框残留勾选也只做手动保存（复选框此时应已置灰）。
    final aiContext = ref.read(optimizeAiContextProvider);
    final useAi = _useAi && aiContext.hasValue && aiContext.value != null;

    final saved = await notifier.submit(
      text: _textController.text,
      useAi: useAi,
      intensityCode: _resolveIntensity(presets, defaultCode),
      tags: _parseTags(_tagsController.text),
    );
    if (saved && mounted) {
      _textController.clear();
      _tagsController.clear();
      if (!useAi) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('灵感已保存')));
      }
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('已识别并填入文字（${result.model}）')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _ocrBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 确保灵感优化任务已注册进全局队列（内部含未注入降级）。
    ref.watch(fragmentsTaskBridgeProvider);
    final view = ref.watch(fragmentsControllerProvider);
    final presetsAsync = ref.watch(intensityPresetsProvider);
    final defaultIntensity =
        ref.watch(defaultIntensityProvider).value ?? 'standard';
    final aiContext = ref.watch(optimizeAiContextProvider);

    ref.listen<FragmentsViewState>(fragmentsControllerProvider, (
      previous,
      next,
    ) {
      final error = next.lastError;
      if (error != null && error != previous?.lastError) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error)));
        ref.read(fragmentsControllerProvider.notifier).clearError();
      }
    });

    final presets = presetsAsync.value ?? const [];
    final aiDisabledReason = _aiDisabledReason(aiContext);
    final visible = filterFragments(view.fragments, view.filter);
    final allTags = collectTags(view.fragments);
    final notifier = ref.read(fragmentsControllerProvider.notifier);
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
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
            icon: Icons.lightbulb_outline_rounded,
            count: '${view.fragments.length} 条',
            actions: [
              if (mobile)
                TextButton.icon(
                  onPressed: () => setState(() => _showOptions = !_showOptions),
                  label: const Text('保存选项'),
                  icon: Icon(
                    _showOptions ? Icons.expand_less : Icons.expand_more,
                  ),
                ),
            ],
          );
          final editor = _EntryCard(
            textController: _textController,
            tagsController: _tagsController,
            useAi: _useAi,
            onUseAiChanged: (value) => setState(() => _useAi = value),
            aiEnabled: aiDisabledReason == null,
            aiDisabledReason: aiDisabledReason,
            presets: presets,
            selectedIntensity: _resolveIntensity(presets, defaultIntensity),
            onIntensityChanged: (code) => setState(() => _intensityCode = code),
            onSubmit: _submit,
            onOcr: _ocrBusy ? null : _ocrImage,
            ocrBusy: _ocrBusy,
            mobile: mobile,
            side: side,
            showOptions: _showOptions,
            stackActions: width <= 340,
          );
          final filters = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommandSearchField(
                controller: _searchController,
                hintText: '搜索标题或原文',
                onChanged: notifier.setKeyword,
              ),
              if (allTags.isNotEmpty)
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
                  AppTheme.sectionGap,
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
                          hint: '随手记下第一条灵感。勾选「AI 优化后保存」可自动纠错、提炼并打标签。',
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
                      return _FragmentCard(
                        fragment: fragment,
                        optimizing: view.isOptimizing(fragment.id),
                        dateFormat: dateFormat,
                        compact: mobile,
                        onOpen: () => _openDetail(fragment.id),
                        onTagTap: notifier.setTagFilter,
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
                                ? 352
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
      data: (context) => context == null ? aiNotConfiguredMessage : null,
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
    required this.presets,
    required this.selectedIntensity,
    required this.onIntensityChanged,
    required this.onSubmit,
    required this.onOcr,
    required this.mobile,
    required this.side,
    required this.showOptions,
    required this.stackActions,
    this.ocrBusy = false,
  });

  final TextEditingController textController;
  final TextEditingController tagsController;
  final bool useAi;
  final ValueChanged<bool> onUseAiChanged;
  final bool aiEnabled;
  final String? aiDisabledReason;
  final List<IntensityPreset> presets;
  final String selectedIntensity;
  final ValueChanged<String> onIntensityChanged;
  final VoidCallback onSubmit;

  /// 图片 OCR（识别后把文字追加进输入框）；null = 进行中禁用。
  final VoidCallback? onOcr;
  final bool ocrBusy;
  final bool mobile;
  final bool side;
  final bool showOptions;
  final bool stackActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actions = <Widget>[
      OutlinedButton.icon(
        onPressed: onOcr,
        icon: ocrBusy
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.image_search, size: 18),
        label: Text(ocrBusy ? '识别中…' : '图片 OCR'),
      ),
      FilledButton.icon(
        onPressed: onSubmit,
        icon: const Icon(Icons.save_outlined, size: 18),
        label: const Text('保存灵感'),
      ),
    ];
    final options = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppTheme.controlGap,
      runSpacing: AppTheme.controlGap,
      children: [
        Tooltip(
          message: aiDisabledReason ?? '',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: useAi,
                onChanged: aiEnabled
                    ? (value) => onUseAiChanged(value ?? false)
                    : null,
              ),
              const Text('AI 优化后保存'),
            ],
          ),
        ),
        SizedBox(
          width: 144,
          child: Row(
            children: [
              const Text('强度'),
              const SizedBox(width: AppTheme.controlGap),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: presets.any((p) => p.code == selectedIntensity)
                      ? selectedIntensity
                      : null,
                  hint: const Text('选择强度'),
                  items: [
                    for (final preset in presets)
                      DropdownMenuItem(
                        value: preset.code,
                        child: Text(
                          preset.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (code) {
                    if (code != null) onIntensityChanged(code);
                  },
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: side || mobile ? double.infinity : 240,
          child: TextField(
            controller: tagsController,
            decoration: const InputDecoration(hintText: '标签（逗号/空格分隔，可空）'),
          ),
        ),
      ],
    );
    return Card(
      child: Padding(
        padding: mobile
            ? const EdgeInsets.symmetric(
                horizontal: AppTheme.panelGap,
                vertical: AppTheme.smallGap,
              )
            : AppTheme.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!mobile) Text('记录灵感', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppTheme.controlGap),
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
                    ? 8
                    : 3,
                maxLines: side ? 16 : 6,
                keyboardType: TextInputType.multiline,
                style: theme.textTheme.bodyMedium,
                decoration: InputDecoration(
                  labelText: mobile ? '记录灵感' : null,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  hintText: '随手记下灵感，Enter 换行，Ctrl+Enter 提交',
                  hintMaxLines: 2,
                  contentPadding: mobile
                      ? const EdgeInsets.symmetric(
                          horizontal: AppTheme.panelGap,
                          vertical: AppTheme.controlGap,
                        )
                      : null,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            if (!mobile || showOptions) ...[
              const SizedBox(height: AppTheme.controlGap),
              options,
              const SizedBox(height: AppTheme.controlGap),
            ],
            if (mobile && !showOptions)
              const SizedBox(height: AppTheme.smallGap),
            if (stackActions)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: actions,
              )
            else
              Wrap(
                alignment: WrapAlignment.end,
                spacing: AppTheme.controlGap,
                runSpacing: AppTheme.smallGap,
                children: actions,
              ),
          ],
        ),
      ),
    );
  }
}

/// 列表卡片。
class _FragmentCard extends StatelessWidget {
  const _FragmentCard({
    required this.fragment,
    required this.optimizing,
    required this.dateFormat,
    required this.compact,
    required this.onOpen,
    required this.onTagTap,
  });

  final Fragment fragment;
  final bool optimizing;
  final DateFormat dateFormat;
  final bool compact;
  final VoidCallback onOpen;
  final ValueChanged<String> onTagTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: AppTheme.cardCorners,
        onTap: onOpen,
        child: Padding(
          padding: compact
              ? const EdgeInsets.symmetric(
                  horizontal: AppTheme.panelGap,
                  vertical: AppTheme.smallGap,
                )
              : AppTheme.toolbarPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      fragment.title.isEmpty ? '未命名灵感' : fragment.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: AppTheme.controlGap),
                  fragmentStatusBadge(
                    context,
                    fragment,
                    optimizing: optimizing,
                  ),
                ],
              ),
              if (!compact) const SizedBox(height: AppTheme.smallGap),
              Text(
                fragment.rawText,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (!compact) const SizedBox(height: AppTheme.controlGap),
              Row(
                children: [
                  Text(
                    dateFormat.format(fragment.createdAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.tertiaryTextColor(context),
                    ),
                  ),
                  const SizedBox(width: AppTheme.panelGap),
                  Expanded(
                    child: compact
                        ? Text(
                            decodeTags(fragment.tags).join('  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          )
                        : TagChipList(
                            tags: decodeTags(fragment.tags),
                            maxVisible: 4,
                            onTagTap: onTagTap,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
