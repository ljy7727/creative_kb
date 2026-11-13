import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/router.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/workspace_header.dart';
import '../services/kb_providers.dart';
import '../widgets/category_tree.dart';
import '../widgets/kb_widgets.dart';
import 'kb_research_page.dart';

/// 模块3 创作资料库首页（docs/02 D4）：
/// 宽屏 = 左分类树 + 右条目列表双栏；窄屏 = 列表 + 底部弹层选分类。
class KbPage extends ConsumerStatefulWidget {
  const KbPage({super.key});

  @override
  ConsumerState<KbPage> createState() => _KbPageState();
}

class _KbPageState extends ConsumerState<KbPage> {
  final _keywordController = TextEditingController();
  String? _selectedCategory;
  String _keyword = '';
  _EntrySort _sort = _EntrySort.updated;

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _keywordController.clear();
    setState(() {
      _keyword = '';
      _selectedCategory = null;
    });
  }

  void _openWizard() {
    Navigator.of(context).pushNamed(RoutePaths.kbIngest);
  }

  void _openSearch() {
    Navigator.of(context).pushNamed(RoutePaths.kbSearch);
  }

  void _openResearch() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const KbResearchPage()));
  }

  void _openEntry(int entryId) => navigateToKbEntry(context, entryId);

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(kbDbProvider);
    if (db == null) {
      return const Scaffold(
        body: EmptyState(
          icon: Icons.storage_outlined,
          title: '数据库尚未初始化',
          hint: '请从应用入口正常启动（main 中完成数据库注入）。',
        ),
      );
    }
    final entriesAsync = ref.watch(kbEntriesStreamProvider);
    return Scaffold(
      body: entriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          icon: Icons.error_outline,
          title: '资料库加载失败',
          hint: '$error',
          actionLabel: '重试',
          onAction: () => ref.invalidate(kbEntriesStreamProvider),
        ),
        data: (entries) {
          final tree = ref.watch(kbCategoriesStreamProvider).value ?? const [];
          final categoryPaths = [
            for (final c in tree) c.path,
            // 条目引用但分类行缺失的路径也纳入树，保证可筛选。
            for (final e in entries)
              if (!tree.any((c) => c.path == e.categoryPath)) e.categoryPath,
          ];
          final nodes = buildCategoryTree(categoryPaths);
          final counts = ref.watch(kbCategoryCountsProvider);
          final keyword = _keyword.trim().toLowerCase();
          final visible = entries.where((entry) {
            return (_selectedCategory == null ||
                    inCategorySubtree(
                      entry.categoryPath,
                      _selectedCategory!,
                    )) &&
                (keyword.isEmpty ||
                    '${entry.entryName} ${entry.summary} ${entry.contentMd} ${entry.tags}'
                        .toLowerCase()
                        .contains(keyword));
          }).toList();
          visible.sort((a, b) {
            final order = switch (_sort) {
              _EntrySort.updated => b.updatedAt.compareTo(a.updatedAt),
              _EntrySort.created => b.createdAt.compareTo(a.createdAt),
              _EntrySort.name => a.entryName.compareTo(b.entryName),
            };
            return order != 0 ? order : b.id.compareTo(a.id);
          });
          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final header = _Header(
                onSearch: _openSearch,
                onWizard: _openWizard,
                onResearch: _openResearch,
                onKeywordChanged: (value) => setState(() => _keyword = value),
                keywordController: _keywordController,
                onClearKeyword: () {
                  _keywordController.clear();
                  setState(() => _keyword = '');
                },
                onClearFilters: _clearFilters,
                filtered: keyword.isNotEmpty || _selectedCategory != null,
                visibleCount: visible.length,
                sort: _sort,
                onSortChanged: (sort) => setState(() => _sort = sort),
                entryCount: entries.length,
                categoryLabel: _selectedCategory,
                showCategoryButton: !wide,
                onSelectCategory: wide
                    ? null
                    : () => _showCategorySheet(context, nodes, counts),
              );
              final listPane = visible.isEmpty
                  ? EmptyState(
                      icon: Icons.menu_book_outlined,
                      title: entries.isEmpty ? '资料库还是空的' : '没有符合条件的条目',
                      hint: entries.isEmpty
                          ? '通过入库向导粘贴文本或导入 TXT/MD 文件，AI 帮你清洗、分类、结构化入库。'
                          : '试试更短的关键词，或清除分类和关键词筛选。',
                      actionLabel: entries.isEmpty ? '打开入库向导' : '清除筛选',
                      onAction: entries.isEmpty ? _openWizard : _clearFilters,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final entry = visible[index];
                        return KbEntryTile(
                          entry: entry,
                          onTap: () => _openEntry(entry.id),
                        );
                      },
                    );
              if (!wide) {
                return SafeArea(
                  child: Column(
                    children: [
                      header,
                      const Divider(height: 1),
                      Expanded(child: listPane),
                    ],
                  ),
                );
              }
              return SafeArea(
                child: Column(
                  children: [
                    header,
                    const Divider(height: 1),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 280,
                            child: ListView(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              children: [
                                ListTile(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  selected: _selectedCategory == null,
                                  title: Text(
                                    '全部条目（${counts.values.fold<int>(0, (a, b) => a + b)}）',
                                    style: TextStyle(
                                      fontWeight: _selectedCategory == null
                                          ? FontWeight.bold
                                          : null,
                                    ),
                                  ),
                                  onTap: () =>
                                      setState(() => _selectedCategory = null),
                                ),
                                CategoryTreeView(
                                  nodes: nodes,
                                  directCounts: counts,
                                  selectedPath: _selectedCategory,
                                  onSelect: (path) =>
                                      setState(() => _selectedCategory = path),
                                ),
                              ],
                            ),
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(child: listPane),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showCategorySheet(
    BuildContext context,
    List<CategoryNode> nodes,
    Map<String, int> counts,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              ListTile(
                title: const Text('全部条目'),
                trailing: counts.isEmpty
                    ? null
                    : Text('${counts.values.fold<int>(0, (a, b) => a + b)}'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  setState(() => _selectedCategory = null);
                },
              ),
              CategoryTreeView(
                nodes: nodes,
                directCounts: counts,
                selectedPath: _selectedCategory,
                onSelect: (path) {
                  Navigator.of(sheetContext).pop();
                  setState(() => _selectedCategory = path);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _EntrySort {
  updated('最近更新'),
  created('最新入库'),
  name('名称排序');

  const _EntrySort(this.label);
  final String label;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onSearch,
    required this.onWizard,
    required this.onResearch,
    required this.showCategoryButton,
    required this.onKeywordChanged,
    required this.entryCount,
    required this.visibleCount,
    required this.keywordController,
    required this.onClearKeyword,
    required this.onClearFilters,
    required this.filtered,
    required this.sort,
    required this.onSortChanged,
    this.categoryLabel,
    this.onSelectCategory,
  });

  final VoidCallback onSearch;
  final VoidCallback onWizard;
  final VoidCallback onResearch;
  final bool showCategoryButton;
  final VoidCallback? onSelectCategory;
  final ValueChanged<String> onKeywordChanged;
  final int entryCount;
  final int visibleCount;
  final TextEditingController keywordController;
  final VoidCallback onClearKeyword;
  final VoidCallback onClearFilters;
  final bool filtered;
  final _EntrySort sort;
  final ValueChanged<_EntrySort> onSortChanged;
  final String? categoryLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        WorkspaceHeader(
          title: '资料库',
          subtitle: '将零散资料整理成有结构、可关联、可检索的创作积累。',
          icon: Icons.inventory_2_outlined,
          actions: [
            OutlinedButton.icon(
              onPressed: onResearch,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('AI 搜集'),
            ),
            FilledButton.icon(
              onPressed: onWizard,
              icon: const Icon(Icons.add),
              label: const Text('入库向导'),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: keywordController,
                  onChanged: onKeywordChanged,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: '快速筛选名称、摘要、正文或标签',
                    suffixIcon: keywordController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清除关键词',
                            onPressed: onClearKeyword,
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: '关键词与语义检索',
                onPressed: onSearch,
                icon: const Icon(Icons.manage_search),
              ),
              if (showCategoryButton)
                IconButton.outlined(
                  tooltip: '按分类筛选',
                  onPressed: onSelectCategory,
                  icon: const Icon(Icons.account_tree_outlined),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  filtered
                      ? '${categoryLabel ?? '全部资料'} · $visibleCount / $entryCount 条'
                      : '全部资料 · $entryCount 条收藏',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                PopupMenuButton<_EntrySort>(
                  tooltip: '条目排序',
                  initialValue: sort,
                  onSelected: onSortChanged,
                  itemBuilder: (_) => [
                    for (final value in _EntrySort.values)
                      PopupMenuItem(value: value, child: Text(value.label)),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sort, size: 18),
                        const SizedBox(width: 4),
                        Text(sort.label),
                        const Icon(Icons.expand_more, size: 18),
                      ],
                    ),
                  ),
                ),
                if (filtered)
                  TextButton(
                    onPressed: onClearFilters,
                    child: const Text('清除筛选'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
