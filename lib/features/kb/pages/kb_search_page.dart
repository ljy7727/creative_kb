import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/search/hybrid_search.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/record_tile.dart';
import '../../../shared/theme.dart';
import '../providers/kb_providers.dart';
import '../widgets/category_tree.dart';
import '../widgets/kb_widgets.dart';

/// 资料检索页（docs/02 D4）：单一搜索框，关键词（FTS 加权）+ 语义（余弦）
/// 混合排序；未配置嵌入模型时纯 FTS 并提示。左侧分类树可折叠带计数，
/// 结果列表（标题/摘要/标签/可信度色点），点击进详情。
class KbSearchPage extends ConsumerStatefulWidget {
  const KbSearchPage({super.key});

  @override
  ConsumerState<KbSearchPage> createState() => _KbSearchPageState();
}

class _KbSearchPageState extends ConsumerState<KbSearchPage> {
  final _queryController = TextEditingController();
  HybridSearchResult? _result;
  bool _searching = false;
  String? _error;
  String? _selectedCategory;
  int _queryRevision = 0;

  void _resetResults() {
    _queryRevision++;
    _searching = false;
    _result = null;
    _error = null;
  }

  void _selectCategory(String? path) {
    setState(() {
      _selectedCategory = path;
      _resetResults();
    });
    // 已经输入关键词时，换分类后直接给出新结果。
    if (_queryController.text.trim().isNotEmpty) _runSearch();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final query = _queryController.text.trim();
    if (query.isEmpty || _searching) return;
    final revision = _queryRevision;
    final category = _selectedCategory;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      HybridEmbedding? semantic;
      String? configNotice;
      try {
        final config = await ref.read(embeddingConfigProvider.future);
        if (!mounted || revision != _queryRevision) return;
        if (config != null) {
          final gateway = ref.read(kbAiGatewayProvider);
          final model = config.model;
          semantic = HybridEmbedding(
            model: model,
            embed: (text) => gateway.embed(model: model, text: text),
          );
        }
      } catch (_) {
        configNotice = '语义检索暂时不可用，已使用本地关键词检索。';
      }
      if (!mounted || revision != _queryRevision) return;
      final service = ref.read(hybridSearchServiceProvider);
      final result = await service.search(
        query,
        semantic: semantic,
        categoryPath: category,
      );
      if (!mounted || revision != _queryRevision) return;
      setState(
        () => _result = configNotice == null
            ? result
            : HybridSearchResult(
                hits: result.hits,
                semanticUsed: result.semanticUsed,
                notice: configNotice,
              ),
      );
    } catch (e) {
      if (!mounted || revision != _queryRevision) return;
      setState(() => _error = '检索失败：$e');
    } finally {
      if (mounted && revision == _queryRevision) {
        setState(() => _searching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tree =
        ref.watch(kbCategoriesStreamProvider).value ?? const <KbCategory>[];
    final counts = ref.watch(kbCategoryCountsProvider);
    final nodes = buildCategoryTree([for (final c in tree) c.path]);
    final showTree = (tree.isNotEmpty || counts.isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: const Text('搜索资料')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final resultsPane = _buildResults(context);
          if (!wide) {
            return Column(
              children: [
                _SearchBar(
                  controller: _queryController,
                  searching: _searching,
                  onSubmit: _runSearch,
                  onChanged: (_) => setState(_resetResults),
                  selectedCategory: _selectedCategory,
                  onPickCategory: showTree
                      ? () => _showCategorySheet(context, nodes, counts)
                      : null,
                ),
                _buildNotice(),
                Expanded(child: resultsPane),
              ],
            );
          }
          return Column(
            children: [
              _SearchBar(
                controller: _queryController,
                searching: _searching,
                onSubmit: _runSearch,
                onChanged: (_) => setState(_resetResults),
              ),
              _buildNotice(),
              const Divider(height: 1),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showTree) ...[
                      SizedBox(
                        width: 240,
                        child: ListView(
                          padding: const EdgeInsets.all(AppTheme.controlGap),
                          children: [
                            SideNavTile(
                              label: '全部分类',
                              selected: _selectedCategory == null,
                              onTap: () => _selectCategory(null),
                            ),
                            CategoryTreeView(
                              nodes: nodes,
                              directCounts: counts,
                              selectedPath: _selectedCategory,
                              onSelect: _selectCategory,
                            ),
                          ],
                        ),
                      ),
                      const VerticalDivider(width: 1),
                    ],
                    Expanded(child: resultsPane),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildNotice() {
    final notice = _result?.notice;
    if (notice == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: NoticeBar(notice),
    );
  }

  Widget _buildResults(BuildContext context) {
    if (_error != null) {
      return EmptyState(
        icon: Icons.error_outline,
        title: '检索失败',
        hint: _error,
        actionLabel: '重试',
        onAction: _runSearch,
      );
    }
    if (_result == null) {
      // 未搜索时展示最近条目（浏览模式）。
      var entries =
          ref.watch(kbEntriesStreamProvider).value ?? const <KbEntry>[];
      if (_selectedCategory != null) {
        entries = entries
            .where(
              (entry) =>
                  inCategorySubtree(entry.categoryPath, _selectedCategory!),
            )
            .toList();
      }
      if (entries.isEmpty) {
        return const EmptyState(
          icon: Icons.search,
          title: '这里还没有资料',
          hint: '入库后就能在这里搜索。',
        );
      }
      return _EntryList(entries: entries.take(30).toList());
    }
    final hits = _result!.hits;
    if (hits.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off,
        title: '没有匹配的资料',
        hint: '换个关键词试试，或者放宽分类。',
      );
    }
    return _EntryList(entries: [for (final hit in hits) hit.entry]);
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
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              ListTile(
                title: const Text('全部分类'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _selectCategory(null);
                },
              ),
              CategoryTreeView(
                nodes: nodes,
                directCounts: counts,
                selectedPath: _selectedCategory,
                onSelect: (path) {
                  Navigator.of(sheetContext).pop();
                  _selectCategory(path);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.searching,
    required this.onSubmit,
    required this.onChanged,
    this.selectedCategory,
    this.onPickCategory,
  });

  final TextEditingController controller;
  final bool searching;
  final VoidCallback onSubmit;
  final ValueChanged<String> onChanged;
  final String? selectedCategory;
  final VoidCallback? onPickCategory;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => onSubmit(),
              onChanged: onChanged,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: '输入关键词，例如：宗门 护山大阵',
                suffixIcon: searching
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: searching ? null : onSubmit,
            child: const Text('检索'),
          ),
          if (onPickCategory != null) ...[
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: selectedCategory == null
                  ? '按分类筛选'
                  : '当前分类：$selectedCategory',
              isSelected: selectedCategory != null,
              onPressed: onPickCategory,
              icon: const Icon(Icons.account_tree_outlined),
            ),
          ],
        ],
      ),
    );
  }
}

class _EntryList extends StatelessWidget {
  const _EntryList({required this.entries});

  final List<KbEntry> entries;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: AppTheme.scrollPadding(context),
    itemCount: entries.length,
    separatorBuilder: (_, _) => const SizedBox(height: AppTheme.controlGap),
    itemBuilder: (context, index) => KbEntryTile(
      entry: entries[index],
      onTap: () => navigateToKbEntry(context, entries[index].id),
    ),
  );
}
