import 'package:flutter/material.dart';

import '../../../shared/record_tile.dart';

/// 分类树节点（path 形如「仙侠设定/势力宗门」，docs/01 第三节）。
class CategoryNode {
  CategoryNode({required this.label, required this.path});

  final String label;
  final String path;
  final List<CategoryNode> children = [];

  /// 含子分类的条目总数（docs/02 D4：树节点含每类计数）。
  int totalCount(Map<String, int> directCounts) {
    var total = directCounts[path] ?? 0;
    for (final child in children) {
      total += child.totalCount(directCounts);
    }
    return total;
  }
}

/// 由扁平 path 列表构建树（去重、逐级补父、按名称排序）。
List<CategoryNode> buildCategoryTree(Iterable<String> paths) {
  final root = CategoryNode(label: '', path: '');
  for (final path in paths.toSet()) {
    final segments = path.split('/');
    var current = root;
    var built = '';
    for (final segment in segments) {
      final label = segment.trim();
      if (label.isEmpty) continue;
      built = built.isEmpty ? label : '$built/$label';
      CategoryNode? child;
      for (final existing in current.children) {
        if (existing.label == label) {
          child = existing;
          break;
        }
      }
      child ??= () {
        final node = CategoryNode(label: label, path: built);
        current.children.add(node);
        return node;
      }();
      current = child;
    }
  }
  void sortDeep(CategoryNode node) {
    node.children.sort((a, b) => a.label.compareTo(b.label));
    for (final child in node.children) {
      sortDeep(child);
    }
  }

  sortDeep(root);
  return root.children;
}

/// [entryCategoryPath] 是否落在 [selectedPath] 子树内。
bool inCategorySubtree(String entryCategoryPath, String selectedPath) {
  return entryCategoryPath == selectedPath ||
      entryCategoryPath.startsWith('$selectedPath/');
}

/// 可折叠分类树：点名称按该类（含子类）筛选，点箭头展开（docs/02 D4）。
class CategoryTreeView extends StatefulWidget {
  const CategoryTreeView({
    super.key,
    required this.nodes,
    required this.directCounts,
    this.selectedPath,
    this.onSelect,
  });

  final List<CategoryNode> nodes;
  final Map<String, int> directCounts;
  final String? selectedPath;
  final ValueChanged<String?>? onSelect;

  @override
  State<CategoryTreeView> createState() => _CategoryTreeViewState();
}

class _CategoryTreeViewState extends State<CategoryTreeView> {
  /// 用户手动改过的展开状态；其余节点默认展开第一层。
  final _toggled = <String, bool>{};

  bool _expanded(CategoryNode node, int depth) {
    final selected = widget.selectedPath;
    return _toggled[node.path] ??
        (depth == 0 ||
            (selected != null && inCategorySubtree(selected, node.path)));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final node in widget.nodes) ..._rows(node, 0)],
  );

  List<Widget> _rows(CategoryNode node, int depth) {
    final expanded = node.children.isNotEmpty && _expanded(node, depth);
    return [
      SideNavTile(
        key: ValueKey('category-${node.path}'),
        label: node.label,
        count: node.totalCount(widget.directCounts),
        indent: depth * 16,
        selected: widget.selectedPath == node.path,
        onTap: widget.onSelect == null
            ? null
            : () => widget.onSelect!(node.path),
        leading: SizedBox(
          width: 28,
          child: node.children.isEmpty
              ? null
              : Align(
                  alignment: Alignment.centerLeft,
                  child: InkResponse(
                    radius: 16,
                    onTap: () =>
                        setState(() => _toggled[node.path] = !expanded),
                    child: Icon(
                      expanded ? Icons.expand_more : Icons.chevron_right,
                      size: 20,
                      semanticLabel: '${expanded ? '收起' : '展开'}${node.label}',
                    ),
                  ),
                ),
        ),
      ),
      if (expanded)
        for (final child in node.children) ..._rows(child, depth + 1),
    ];
  }
}
