import 'package:flutter/material.dart';

import 'breakpoints.dart';
import 'empty_state.dart';
import 'record_tile.dart';
import 'theme.dart';

/// 单栏时页头和搜索随列表滚动。分栏时列表和详情独立滚动。
class MasterDetailLayout extends StatelessWidget {
  const MasterDetailLayout({
    super.key,
    required this.header,
    required this.filters,
    required this.itemCount,
    required this.itemBuilder,
    required this.empty,
    this.sidebar,
    this.listWidth = 360,
    this.detail,
    this.prompt = '选择一条记录查看详情',
    this.keepEditor = false,
  });

  final Widget header;
  final Widget filters;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final Widget empty;
  final Widget? sidebar;
  final double listWidth;
  final Widget? detail;
  final String prompt;
  final bool keepEditor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final split = AppBreakpoints.hasMasterDetail(context, width);
        // 调窄窗口时保留正在编辑的表单，关闭后恢复单栏路由。
        if (!split && keepEditor && detail != null) return detail!;
        final panes = split || sidebar != null;
        final fixedFilters = panes && constraints.maxHeight >= 480;
        final gutter = panes
            ? AppTheme.sectionGap
            : AppBreakpoints.gutter(context, width);
        final tools = Padding(
          padding: AppTheme.toolbarPadding.copyWith(
            left: gutter,
            right: gutter,
          ),
          child: filters,
        );
        final scroll = CustomScrollView(
          primary: false,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (!panes) SliverToBoxAdapter(child: header),
            if (!fixedFilters) SliverToBoxAdapter(child: tools),
            if (itemCount == 0)
              SliverFillRemaining(hasScrollBody: false, child: empty)
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  panes ? AppTheme.controlGap : gutter,
                  0,
                  panes ? AppTheme.controlGap : gutter,
                  AppTheme.gutter + MediaQuery.viewInsetsOf(context).bottom,
                ),
                sliver: SliverList.separated(
                  itemCount: itemCount,
                  itemBuilder: itemBuilder,
                  separatorBuilder: (_, _) => SizedBox(
                    height: panes ? AppTheme.tinyGap : AppTheme.controlGap,
                  ),
                ),
              ),
          ],
        );
        if (!panes) return scroll;
        final scheme = Theme.of(context).colorScheme;
        final list = RecordListStyle(
          flat: true,
          child: fixedFilters
              ? Column(
                  children: [
                    tools,
                    Expanded(child: scroll),
                  ],
                )
              : scroll,
        );
        final sidebarWidth = sidebar == null
            ? 0.0
            : split
            ? (width * 0.19).clamp(176.0, 212.0).toDouble()
            : 200.0;
        final available = (width - sidebarWidth - AppTheme.largeGap).clamp(
          0.0,
          double.infinity,
        );
        final preferred = sidebar == null
            ? (available * 0.36).clamp(300.0, listWidth).toDouble()
            : (available * 0.38).clamp(288.0, 360.0).toDouble();
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.maxContent,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.gutter,
                      0,
                      AppTheme.gutter,
                      AppTheme.inset,
                    ),
                    child: Material(
                      shape: RoundedRectangleBorder(
                        borderRadius: AppTheme.panelCorners,
                        side: BorderSide(color: scheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      color: scheme.surface,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (sidebar != null) ...[
                            SizedBox(width: sidebarWidth, child: sidebar),
                            const VerticalDivider(width: 1),
                          ],
                          if (!split)
                            Expanded(child: list)
                          else ...[
                            SizedBox(width: preferred, child: list),
                            const VerticalDivider(width: 1),
                            Expanded(
                              child:
                                  detail ??
                                  EmptyState(
                                    compact: true,
                                    icon: Icons.touch_app_outlined,
                                    title: prompt,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 路由与嵌入视图共用操作栏。分栏时列表始终可见，不需要关闭按钮；
/// 窗口调窄、编辑中的详情独占页面时才显示。
class WorkspaceDetail extends StatelessWidget {
  const WorkspaceDetail({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.onClose,
    this.floatingActionButton,
  });
  final String title;
  final Widget body;
  final List<Widget> actions;
  final VoidCallback? onClose;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final embedded = onClose != null;
    final bar = AppBar(
      primary: !embedded,
      automaticallyImplyLeading: !embedded,
      backgroundColor: embedded ? Theme.of(context).colorScheme.surface : null,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actionsPadding: const EdgeInsets.only(right: AppTheme.controlGap),
      actions: [
        ...actions,
        if (embedded &&
            AppBreakpoints.shellWidth(context, 0) < AppBreakpoints.workspaceMin)
          IconButton(
            tooltip: '关闭详情',
            onPressed: onClose,
            icon: const Icon(Icons.close),
          ),
      ],
    );
    if (!embedded) {
      return Scaffold(
        appBar: bar,
        body: body,
        floatingActionButton: floatingActionButton,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: Theme.of(context).appBarTheme.toolbarHeight,
          child: bar,
        ),
        const Divider(height: 1),
        Expanded(child: body),
      ],
    );
  }
}

Future<bool> confirmDiscardChanges(BuildContext context, String label) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('放弃未保存内容？'),
      content: Text('离开后，当前$label的修改将丢失。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('继续编辑'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('放弃并切换'),
        ),
      ],
    ),
  );
  return discard == true;
}

class CommandSearchField extends StatelessWidget {
  const CommandSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.clearTooltip = '清空搜索',
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final String clearTooltip;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, size: 20),
          hintText: hintText,
          hintMaxLines: 1,
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: clearTooltip,
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
      ),
    );
  }
}

class FilterChipRow extends StatelessWidget {
  const FilterChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 6, children: children),
    );
  }
}

/// 分栏时右侧该显示哪一条：没有选择就取第一条；当前条目被筛选条件排除时
/// 改为第一条命中的，避免右侧内容和列表对不上。
///
/// 刚新建、列表还没刷新到的条目不在 [all] 里，保持选中。
int? followSelection(
  int? selected, {
  required Iterable<int> all,
  required Iterable<int> visible,
}) {
  if (visible.isEmpty) return selected;
  final filteredOut = all.contains(selected) && !visible.contains(selected);
  return selected == null || filteredOut ? visible.first : selected;
}
