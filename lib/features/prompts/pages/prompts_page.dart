import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/router.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/record_tile.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../../../shared/workspace_header.dart';
import '../models/prompt_models.dart';
import '../providers/prompts_providers.dart';
import '../services/prompt_variables.dart';
import 'prompt_detail_page.dart';
import 'prompt_edit_page.dart';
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
              subtitle: const Text('小说、AI 绘画、Agent 三种四段式模板'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openCreate();
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('用 AI 从灵感生成'),
              subtitle: Text(
                aiReady ? '选几条灵感，一次生成 3 个风格版本' : '先到「设置 → DeepSeek」填写 API Key',
              ),
              enabled: aiReady,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openGenerate();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreate() async {
    final id = await Navigator.of(
      context,
    ).push<int>(MaterialPageRoute<int>(builder: (_) => const PromptEditPage()));
    if (id != null && mounted) setState(() => _selectedPromptId = id);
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
          error: (error, _) => EmptyState(
            icon: Icons.error_outline,
            title: '提示词加载失败',
            hint: '$error',
            actionLabel: '重试',
            onAction: () => ref.invalidate(promptListProvider),
          ),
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
            // 分栏时右侧不留空：没有选择就打开第一条。
            if (split && _selectedPromptId == null && prompts.isNotEmpty) {
              _selectedPromptId = prompts.first.id;
            }
            final selectedId = _selectedPromptId;
            return MasterDetailLayout(
              header: WorkspaceHeader(
                title: '提示词',
                subtitle: '把有效的表达，沉淀成可以反复使用的创作工具。',
                actions: [
                  if (split)
                    Tooltip(
                      message: aiReady ? '' : '先到「设置 → DeepSeek」填写 API Key',
                      child: OutlinedButton.icon(
                        onPressed: aiReady ? _openGenerate : null,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('从灵感生成'),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: split ? _openCreate : _showCreateMenu,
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
                  if (!split) ...[
                    const SizedBox(height: AppTheme.controlGap),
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
                ],
              ),
              itemCount: prompts.length,
              itemBuilder: (_, index) {
                final prompt = prompts[index];
                return _PromptTile(
                  prompt: prompt,
                  selected: split && selectedId == prompt.id,
                  onTap: () => _openDetail(prompt.id, embedded: split),
                );
              },
              empty: EmptyState(
                compact: split,
                icon: Icons.auto_awesome_outlined,
                title: filtered ? '没有匹配的提示词' : '还没有提示词',
                hint: filtered
                    ? '更换关键词，或清除类型与分类筛选。'
                    : '从模板开始，或让 AI 根据灵感生成 3 个风格版本。',
                actionLabel: filtered ? '清除筛选' : '从模板新建',
                onAction: filtered
                    ? () {
                        _searchController.clear();
                        notifier.setKeyword('');
                        notifier.setType(null);
                        notifier.setCategory(null);
                      }
                    : _openCreate,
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
      padding: const EdgeInsets.fromLTRB(
        AppTheme.controlGap,
        0,
        AppTheme.controlGap,
        AppTheme.panelGap,
      ),
      children: [
        if (showTypes) ...[
          const SideNavHeading('类型'),
          SideNavTile(
            label: '全部类型',
            icon: Icons.apps,
            selected: filter.type == null,
            onTap: () => notifier.setType(null),
          ),
          for (final type in PromptType.values)
            SideNavTile(
              label: type.label,
              icon: switch (type) {
                PromptType.novel => Icons.menu_book_outlined,
                PromptType.image => Icons.image_outlined,
                PromptType.agent => Icons.smart_toy_outlined,
              },
              selected: filter.type == type,
              onTap: () => notifier.setType(filter.type == type ? null : type),
            ),
        ],
        const SideNavHeading('分类'),
        SideNavTile(
          label: '全部分类',
          icon: Icons.folder_outlined,
          selected: filter.category == null,
          onTap: () => notifier.setCategory(null),
        ),
        for (final category in categories)
          SideNavTile(
            label: category,
            icon: Icons.folder_outlined,
            selected: filter.category == category,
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
  });

  final Prompt prompt;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final variableCount = resolveVariables(
      variablesJson: prompt.variables,
      body: prompt.body,
    ).length;
    final category = prompt.category;
    return RecordTile(
      title: prompt.title,
      snippet: prompt.body,
      meta: [
        prompt.type.label,
        ?category,
        if (variableCount > 0) '$variableCount 个变量',
      ],
      selected: selected,
      onTap: onTap,
    );
  }
}
