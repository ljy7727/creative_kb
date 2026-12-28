import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/router.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/record_tile.dart';
import '../../../shared/text_match.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../../../shared/workspace_header.dart';
import '../providers/kb_providers.dart';
import '../widgets/category_tree.dart';
import '../widgets/kb_widgets.dart';
import 'kb_entry_detail_page.dart';
import 'kb_research_page.dart';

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
  int? _selectedEntryId;
  bool _detailDirty = false;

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

  (List<KbEntry>, String, String?, _EntrySort)? _visibleFor;
  List<KbEntry> _visible = const [];

  /// 筛选加排序后的条目；条件没变就用上次的结果，选中条目时不重算。
  List<KbEntry> _visibleEntries(List<KbEntry> entries, String keyword) {
    final key = (entries, keyword, _selectedCategory, _sort);
    if (key == _visibleFor) return _visible;
    final category = _selectedCategory;
    final result = [
      for (final entry in entries)
        if ((category == null ||
                inCategorySubtree(entry.categoryPath, category)) &&
            (keyword.isEmpty ||
                containsIgnoreCase(entry.entryName, keyword) ||
                containsIgnoreCase(entry.summary, keyword) ||
                containsIgnoreCase(entry.tags, keyword) ||
                containsIgnoreCase(entry.contentMd, keyword)))
          entry,
    ];
    result.sort((a, b) {
      final order = switch (_sort) {
        _EntrySort.updated => b.updatedAt.compareTo(a.updatedAt),
        _EntrySort.created => b.createdAt.compareTo(a.createdAt),
        _EntrySort.name => a.entryName.compareTo(b.entryName),
      };
      return order != 0 ? order : b.id.compareTo(a.id);
    });
    _visibleFor = key;
    return _visible = result;
  }

  GlobalKey _detailKey = GlobalKey();

  Future<void> _selectEntry(int? id) async {
    if (id == _selectedEntryId) return;
    if (_detailDirty && !await confirmDiscardChanges(context, '资料条目')) return;
    if (!mounted) return;
    setState(() {
      _detailKey = GlobalKey();
      _selectedEntryId = id;
      _detailDirty = false;
    });
  }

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
          final nodes = buildCategoryTree([
            for (final c in tree) c.path,
            // 条目引用但分类行缺失的路径也纳入树，保证可筛选。
            for (final e in entries) e.categoryPath,
          ]);
          final counts = ref.watch(kbCategoryCountsProvider);
          final keyword = _keyword.trim();
          final visible = _visibleEntries(entries, keyword);
          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final split = AppBreakpoints.hasMasterDetail(context, width);
              final side = AppBreakpoints.hasSidePanel(context, width);
              // 分栏时右侧不留空：没有选择就打开第一条。
              if (split && !_detailDirty) {
                final next = followSelection(
                  _selectedEntryId,
                  all: entries.map((item) => item.id),
                  visible: visible.map((item) => item.id),
                );
                if (next != _selectedEntryId) _detailKey = GlobalKey();
                _selectedEntryId = next;
              }
              final selectedId = _selectedEntryId;
              return MasterDetailLayout(
                header: WorkspaceHeader(
                  title: '资料库',
                  subtitle: '将零散资料整理成有结构、可关联、可检索的创作积累。',
                  actions: [
                    OutlinedButton.icon(
                      onPressed: _openResearch,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('AI 搜集'),
                    ),
                    FilledButton.icon(
                      onPressed: _openWizard,
                      icon: const Icon(Icons.add),
                      label: const Text('入库向导'),
                    ),
                  ],
                ),
                sidebar: side
                    ? _CategoryPane(
                        nodes: nodes,
                        counts: counts,
                        selectedCategory: _selectedCategory,
                        onSelect: (path) =>
                            setState(() => _selectedCategory = path),
                      )
                    : null,
                filters: _Filters(
                  onSearch: _openSearch,
                  onKeywordChanged: (value) => setState(() => _keyword = value),
                  keywordController: _keywordController,
                  onClearFilters: _clearFilters,
                  filtered: keyword.isNotEmpty || _selectedCategory != null,
                  visibleCount: visible.length,
                  sort: _sort,
                  onSortChanged: (sort) => setState(() => _sort = sort),
                  entryCount: entries.length,
                  categoryLabel: _selectedCategory,
                  onSelectCategory: side
                      ? null
                      : () => _showCategorySheet(context, nodes, counts),
                ),
                empty: EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: entries.isEmpty ? '资料库还是空的' : '没有符合条件的条目',
                  hint: entries.isEmpty
                      ? '通过入库向导粘贴文本或导入 TXT/MD 文件，AI 帮你整理、分类、结构化入库。'
                      : '试试更短的关键词，或清除分类和关键词筛选。',
                  actionLabel: entries.isEmpty ? '打开入库向导' : '清除筛选',
                  onAction: entries.isEmpty ? _openWizard : _clearFilters,
                ),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final entry = visible[index];
                  return KbEntryTile(
                    entry: entry,
                    selected: split && entry.id == selectedId,
                    onTap: () {
                      if (split) {
                        _selectEntry(entry.id);
                      } else {
                        navigateToKbEntry(context, entry.id);
                      }
                    },
                  );
                },
                prompt: '选择一条资料查看详情',
                keepEditor: _detailDirty,
                detail: selectedId == null
                    ? null
                    : KbEntryDetailView(
                        key: _detailKey,
                        entryId: selectedId,
                        onDirtyChanged: (value) =>
                            setState(() => _detailDirty = value),
                        onClose: () => _selectEntry(null),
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
        child: _CategoryPane(
          nodes: nodes,
          counts: counts,
          selectedCategory: _selectedCategory,
          onSelect: (path) {
            Navigator.of(sheetContext).pop();
            setState(() => _selectedCategory = path);
          },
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

class _Filters extends StatelessWidget {
  const _Filters({
    required this.onSearch,
    required this.onKeywordChanged,
    required this.entryCount,
    required this.visibleCount,
    required this.keywordController,
    required this.onClearFilters,
    required this.filtered,
    required this.sort,
    required this.onSortChanged,
    this.categoryLabel,
    this.onSelectCategory,
  });

  final VoidCallback onSearch;
  final VoidCallback? onSelectCategory;
  final ValueChanged<String> onKeywordChanged;
  final int entryCount;
  final int visibleCount;
  final TextEditingController keywordController;
  final VoidCallback onClearFilters;
  final bool filtered;
  final _EntrySort sort;
  final ValueChanged<_EntrySort> onSortChanged;
  final String? categoryLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: CommandSearchField(
                controller: keywordController,
                onChanged: onKeywordChanged,
                hintText: '快速筛选名称、摘要、正文或标签',
                clearTooltip: '清除关键词',
              ),
            ),
            const SizedBox(width: AppTheme.controlGap),
            IconButton.outlined(
              tooltip: '深度检索（按意思找资料）',
              onPressed: onSearch,
              icon: const Icon(Icons.manage_search),
            ),
            if (onSelectCategory != null) ...[
              const SizedBox(width: AppTheme.controlGap),
              IconButton.outlined(
                tooltip: '按分类筛选',
                onPressed: onSelectCategory,
                icon: const Icon(Icons.account_tree_outlined),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppTheme.smallGap),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: AppTheme.panelGap,
              runSpacing: AppTheme.smallGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  filtered
                      ? '${categoryLabel ?? '全部资料'}：$visibleCount / $entryCount 条'
                      : '共 $entryCount 条',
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
                    padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.smallGap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sort, size: 18),
                        const SizedBox(width: AppTheme.smallGap),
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

class _CategoryPane extends StatelessWidget {
  const _CategoryPane({
    required this.nodes,
    required this.counts,
    required this.selectedCategory,
    required this.onSelect,
  });

  final List<CategoryNode> nodes;
  final Map<String, int> counts;
  final String? selectedCategory;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(
        AppTheme.controlGap,
        0,
        AppTheme.controlGap,
        AppTheme.panelGap,
      ),
      children: [
        const SideNavHeading('分类'),
        SideNavTile(
          label: '全部资料',
          count: counts.values.fold<int>(0, (a, b) => a + b),
          leading: const SizedBox(
            width: 28,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.inventory_2_outlined, size: 18),
            ),
          ),
          selected: selectedCategory == null,
          onTap: () => onSelect(null),
        ),
        CategoryTreeView(
          nodes: nodes,
          directCounts: counts,
          selectedPath: selectedCategory,
          onSelect: onSelect,
        ),
      ],
    );
  }
}
