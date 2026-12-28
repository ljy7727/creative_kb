import 'package:creative_kb/shared/markdown_style.dart';
import 'package:creative_kb/shared/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final (name, theme) in [
    ('浅色', AppTheme.light()),
    ('深色', AppTheme.dark()),
  ]) {
    test('$name主题的引用块和链接看得清', () {
      final style = markdownStyle(theme);
      final surface = theme.colorScheme.surface;
      final quote = Color.alphaBlend(
        (style.blockquoteDecoration! as BoxDecoration).color!,
        surface,
      );
      expect(_contrast(style.blockquote!.color!, quote), greaterThan(4.5));
      expect(_contrast(style.a!.color!, surface), greaterThan(4.5));
    });
  }
}
