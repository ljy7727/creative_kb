// 正文 Markdown 的统一样式。
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import 'theme.dart';

/// 组件自带的引用块是写死的浅蓝底、链接是写死的蓝色，深色主题下看不清，
/// 这里全部换成跟随主题的颜色。
MarkdownStyleSheet markdownStyle(ThemeData theme) {
  final scheme = theme.colorScheme;
  return MarkdownStyleSheet.fromTheme(theme).copyWith(
    a: TextStyle(color: scheme.primary),
    blockquotePadding: const EdgeInsets.symmetric(
      horizontal: AppTheme.panelGap,
      vertical: AppTheme.controlGap,
    ),
    blockquoteDecoration: BoxDecoration(
      color: scheme.onSurface.withValues(alpha: 0.05),
      border: Border(left: BorderSide(color: scheme.primary, width: 3)),
    ),
  );
}
