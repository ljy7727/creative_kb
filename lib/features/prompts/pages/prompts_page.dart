import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/router.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../../../shared/workspace_header.dart';
import '../models/prompt_models.dart';
import '../providers/prompts_providers.dart';
import '../services/prompt_templates.dart';
import 'prompt_detail_page.dart';
import 'prompt_generate_page.dart';

/// 模块2 提示词库列表页：类型/分类筛选 + 关键词检索 + 模板新建 / 从碎片生成。
class PromptsPage extends ConsumerStatefulWidget {
  const PromptsPage({super.key});

  @override
  ConsumerState<PromptsPage> createState() => _PromptsPageState();
}

class _PromptsPageState extends ConsumerState<PromptsPage> {
  final TextEditingController _searchController = TextEditingController();
  int? _selectedPromptId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openDetail(int promptId, {required bool embedded}) {
    if (embedded) {
      setState(() => _selectedPromptId = promptId);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        // 路由名与路由常量表一致。
        settings: const RouteSettings(name: RoutePaths.promptDetail),
        builder: (_) => PromptDetailPage(promptId: promptId),
      ),
    );
  }

  void _openGenerate() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: RoutePaths.promptGenerate),
        builder: (_) => const PromptGeneratePage(),
      ),
    );
  }

  void _showCreateMenu() {
    final aiReady = ref.read(promptAiReadyProvider).value ?? false;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('从模板新建'),
              subtitle: const Text('小说 / AI 绘画 / Agent 三类四段式骨架'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showCreateDialog();
              },
            ),
            Tooltip(
              message: aiReady ? '' : '请先在设置中配置 API Key',
              child: ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: const Text('从灵感碎片生成（AI）'),
                subtitle: const Text('选碎片 → 一次生成 3 个风格版本'),
                enabled: aiReady,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openGenerate();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _PromptCreateDialog(),
    );
  }

  Future<void> _confirmDelete(Prompt prompt) async {
    final removed = await deletePromptWithConfirmation(context, ref, prompt);
    if (mounted && removed && _selectedPromptId == prompt.id) {
      setState(() => _selectedPromptId = null);
    }
  }

  void _chooseCategory(List<String> categories, String? current) {
    final notifier = ref.read(promptFilterProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final category in <String?>[null, ...categories])
              ListTile(
                selected: category == current,
                title: Text(category ?? '全部分类'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  notifier.setCategory(category);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(promptFilterProvider);
    final listAsync = ref.watch(promptListProvider);
    final aiReady = ref.watch(promptAiReadyProvider).value ?? false;
    final categories =
        ref.watch(promptCategoriesProvider).value ?? const <String>[];

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) => listAsync.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('加载失败：$error')),
          data: (prompts) {
            final width = constraints.maxWidth;
            final split = AppBreakpoints.hasMasterDetail(context, width);
            final side =
                AppBreakpoints.hasSidePanel(context, width) &&
                (split || categories.length <= 12);
            final notifier = ref.read(promptFilterProvider.notifier);
            final filtered =
                filter.keyword.isNotEmpty ||
                filter.type != null ||
                filter.category != null;
            final selectedId = _selectedPromptId;
            return MasterDetailLayout(
              header: WorkspaceHeader(
                title: '提示词',
                subtitle: '把有效的表达，沉淀成可以反复使用的创作工具。',
                icon: Icons.auto_awesome_outlined,
                actions: [
                  if (split)
                    Tooltip(
                      message: aiReady ? '' : '请先在设置中配置 API Key',
                      child: OutlinedButton.icon(
                        onPressed: aiReady ? _openGenerate : null,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('从灵感碎片生成'),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: split ? _showCreateDialog : _showCreateMenu,
                    icon: const Icon(Icons.add),
                    label: const Text('新建'),
                  ),
                ],
              ),
              sidebar: side
                  ? _PromptCategoryPane(
                      filter: filter,
                      categories: categories,
                      showTypes: split,
                    )
                  : null,
              filters: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: CommandSearchField(
                          controller: _searchController,
                          hintText: '搜索标题或正文',
                          onChanged: notifier.setKeyword,
                        ),
                      ),
                      if (!side && categories.isNotEmpty) ...[
                        const SizedBox(width: AppTheme.controlGap),
                        IconButton.outlined(
                          tooltip: filter.category ?? '分类',
                          isSelected: filter.category != null,
                          onPressed: () =>
                              _chooseCategory(categories, filter.category),
                          icon: const Icon(Icons.folder_outlined),
                        ),
                      ],
                    ],
                  ),
                  if (!split)
                    FilterChipRow(
                      children: [
                        ChoiceChip(
                          label: const Text('全部类型'),
                          selected: filter.type == null,
                          onSelected: (_) => notifier.setType(null),
                        ),
                        for (final type in PromptType.values)
                          ChoiceChip(
                            label: Text(type.label),
                            selected: filter.type == type,
                            onSelected: (selected) =>
                                notifier.setType(selected ? type : null),
                          ),
                        if (!side && filter.category != null)
                          InputChip(
                            label: Text(filter.category!),
                            onDeleted: () => notifier.setCategory(null),
                          ),
                      ],
                    ),
                ],
              ),
              itemCount: prompts.length,
              itemBuilder: (_, index) {
                final prompt = prompts[index];
                return _PromptTile(
                  prompt: prompt,
                  selected: split && selectedId == prompt.id,
                  onTap: () => _openDetail(prompt.id, embedded: split),
                  onDelete: () => _confirmDelete(prompt),
                );
              },
              empty: EmptyState(
                compact: split,
                icon: Icons.auto_awesome_outlined,
                title: filtered ? '没有匹配的提示词' : '还没有提示词',
                hint: filtered
                    ? '更换关键词，或清除类型与分类筛选。'
                    : '从模板开始，或用灵感碎片生成 3 个风格版本。',
                actionLabel: filtered ? '清除筛选' : '从模板新建',
                onAction: filtered
                    ? () {
                        _searchController.clear();
                        notifier.setKeyword('');
                        notifier.setType(null);
                        notifier.setCategory(null);
                      }
                    : _showCreateDialog,
              ),
              prompt: '选择一条提示词查看详情',
              detail: selectedId == null
                  ? null
                  : PromptDetailView(
                      key: ValueKey(selectedId),
                      promptId: selectedId,
                      onClose: () => setState(() => _selectedPromptId = null),
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _PromptCategoryPane extends ConsumerWidget {
  const _PromptCategoryPane({
    required this.filter,
    required this.categories,
    required this.showTypes,
  });

  final PromptFilterState filter;
  final List<String> categories;
  final bool showTypes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(promptFilterProvider.notifier);
    return ListView(
      primary: false,
      padding: AppTheme.compactPagePadding,
      children: [
        if (showTypes) ...[
          Text('类型', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppTheme.controlGap),
          ListTile(
            dense: true,
            selected: filter.type == null,
            title: const Text('全部类型'),
            onTap: () => notifier.setType(null),
          ),
          for (final type in PromptType.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              selected: filter.type == type,
              leading: Icon(
                type == PromptType.novel
                    ? Icons.menu_book_outlined
                    : type == PromptType.image
                    ? Icons.image_outlined
                    : Icons.smart_toy_outlined,
              ),
              title: Text(type.label),
              onTap: () => notifier.setType(filter.type == type ? null : type),
            ),
          const Divider(),
        ],
        Text('分类', style: Theme.of(context).textTheme.titleSmall),
        ListTile(
          dense: true,
          selected: filter.category == null,
          title: const Text('全部分类'),
          onTap: () => notifier.setCategory(null),
        ),
        for (final category in categories)
          ListTile(
            dense: true,
            selected: filter.category == category,
            title: Text(category, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () => notifier.setCategory(category),
          ),
      ],
    );
  }
}

class _PromptTile extends StatelessWidget {
  const _PromptTile({
    required this.prompt,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final Prompt prompt;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final variableCount = PromptVariable.decode(prompt.variables).length;
    final category = (prompt.category == null || prompt.category!.isEmpty)
        ? '未分类'
        : prompt.category!;
    return Card(
      color: selected ? theme.colorScheme.primaryContainer : null,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: AppTheme.toolbarPadding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prompt.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppTheme.tinyGap),
                        Text(
                          '${prompt.type.label} · $category · $variableCount 个变量',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppTheme.smallGap),
                        Text(
                          prompt.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTheme.controlGap),
                  PopupMenuButton<String>(
                    tooltip: '更多操作',
                    onSelected: (action) {
                      if (action == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('删除')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 从模板新建：选类型 → 预填四段式骨架 → 编辑后保存为首版本。
class _PromptCreateDialog extends ConsumerStatefulWidget {
  const _PromptCreateDialog();

  @override
  ConsumerState<_PromptCreateDialog> createState() =>
      _PromptCreateDialogState();
}

class _PromptCreateDialogState extends ConsumerState<_PromptCreateDialog> {
  PromptType _type = PromptType.novel;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  late final TextEditingController _bodyController = TextEditingController(
    text: PromptSkeletonTemplates.byType(_type).render(),
  );

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  /// 防止双击「保存」重复写入。
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    try {
      final title = _titleController.text.trim();
      final body = _bodyController.text.trim();
      if (title.isEmpty || body.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('标题与正文不能为空')));
        return;
      }
      final category = _categoryController.text.trim();
      await ref
          .read(promptRepositoryProvider)
          .create(
            title: title,
            type: _type,
            body: body,
            category: category.isEmpty ? null : category,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存')));
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('从模板新建提示词'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<PromptType>(
                  segments: [
                    for (final template in PromptSkeletonTemplates.all)
                      ButtonSegment(
                        value: template.type,
                        label: Text(template.name),
                      ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (selection) => setState(() {
                    _type = selection.first;
                    _bodyController.text = PromptSkeletonTemplates.byType(_type)
                        .render();
                  }),
                ),
              ),
              const SizedBox(height: AppTheme.panelGap),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: '标题',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppTheme.controlGap),
              TextField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: '分类（可选，如：仙侠/人物描写）',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppTheme.controlGap),
              TextField(
                controller: _bodyController,
                minLines: 8,
                maxLines: 14,
                decoration: const InputDecoration(
                  labelText: '正文（已按模板预填，可直接修改）',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save_outlined),
          label: const Text('保存'),
        ),
      ],
    );
  }
}
