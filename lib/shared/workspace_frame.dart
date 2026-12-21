import 'package:flutter/material.dart';

import 'breakpoints.dart';
import 'empty_state.dart';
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
        final tools = Padding(padding: AppTheme.toolbarPadding, child: filters);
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
                padding: AppTheme.listPadding.copyWith(
                  bottom:
                      AppTheme.gutter + MediaQuery.viewInsetsOf(context).bottom,
                ),
                sliver: SliverList.separated(
                  itemCount: itemCount,
                  itemBuilder: itemBuilder,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTheme.controlGap),
                ),
              ),
          ],
        );
        if (!panes) return scroll;
        final scheme = Theme.of(context).colorScheme;
        final list = fixedFilters
            ? Column(
                children: [
                  tools,
                  Expanded(child: scroll),
                ],
              )
            : scroll;
        final sidebarWidth = sidebar == null
            ? 0.0
            : split
            ? (width * 0.19).clamp(172.0, 220.0).toDouble()
            : 200.0;
        final available = (width - sidebarWidth - AppTheme.largeGap).clamp(
          0.0,
          double.infinity,
        );
        final preferred = sidebar == null
            ? (available * 0.4).clamp(320.0, listWidth).toDouble()
            : (available * 0.43).clamp(296.0, 420.0).toDouble();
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
                      AppTheme.sectionGap,
                      0,
                      AppTheme.sectionGap,
                      AppTheme.sectionGap,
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
                              child: ColoredBox(
                                color: scheme.surfaceContainerLow,
                                child:
                                    detail ??
                                    EmptyState(
                                      compact: true,
                                      icon: Icons.touch_app_outlined,
                                      title: prompt,
                                    ),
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

/// 路由与嵌入视图共用操作栏，嵌入时关闭按钮只清空选择。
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
      backgroundColor: embedded
          ? Theme.of(context).colorScheme.surfaceContainerLow
          : null,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: embedded ? Theme.of(context).textTheme.titleMedium : null,
      ),
      actions: [
        ...actions,
        if (embedded)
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
        SizedBox(height: kToolbarHeight, child: bar),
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
      child: Row(spacing: AppTheme.controlGap, children: children),
    );
  }
}
