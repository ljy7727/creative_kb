import 'package:flutter/material.dart';

import 'theme.dart';

/// 二级页面的正文：居中、限宽、可滚动，底部给键盘让位。
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.children,
    this.maxWidth = AppTheme.formWidth,
  });

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // 用内边距限宽，两侧空白处也能滚动。
      final side = ((constraints.maxWidth - maxWidth) / 2).clamp(
        AppTheme.sectionGap,
        double.infinity,
      );
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          side,
          AppTheme.sectionGap,
          side,
          AppTheme.gutter + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: children,
      );
    },
  );
}

/// 详情与表单里的一个分区：小标题 + 可选说明 + 内容，用留白而非卡片分隔。
class PageSection extends StatelessWidget {
  const PageSection({
    super.key,
    required this.title,
    required this.child,
    this.hint,
    this.trailing,
  });

  final String title;
  final String? hint;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              ?trailing,
            ],
          ),
          if (hint != null) Text(hint!, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppTheme.controlGap),
          child,
        ],
      ),
    );
  }
}

/// 出错、提醒、普通说明三种提示条。
enum NoticeKind { info, warning, error }

class NoticeBar extends StatelessWidget {
  const NoticeBar(
    this.text, {
    super.key,
    this.kind = NoticeKind.info,
    this.action,
  });

  final String text;
  final NoticeKind kind;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color) = switch (kind) {
      NoticeKind.info => (Icons.info_outline, scheme.onSurfaceVariant),
      NoticeKind.warning => (
        Icons.warning_amber_rounded,
        AppTheme.warning(context),
      ),
      NoticeKind.error => (Icons.error_outline, scheme.error),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: kind == NoticeKind.info
            ? scheme.surfaceContainer
            : color.withValues(alpha: 0.1),
        borderRadius: AppTheme.controlCorners,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.panelGap,
          vertical: AppTheme.controlGap,
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: AppTheme.controlGap),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: kind == NoticeKind.error
                      ? scheme.error
                      : scheme.onSurface,
                ),
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: AppTheme.controlGap),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
