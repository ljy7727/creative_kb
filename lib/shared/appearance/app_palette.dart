import 'package:flutter/painting.dart';

import 'scene_catalog.g.dart';

/// 一套主题的配色；[scene] 为真时带同名动态画面（shaders/ 与 assets/scenes/）。
class AppPalette {
  const AppPalette({
    required this.id,
    required this.name,
    required this.group,
    required this.note,
    required this.dark,
    required this.page,
    required this.card,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    this.veil = 0,
    this.scene = false,
    this.apple = false,
  });

  final String id;
  final String name;
  final String group;
  final String note;
  final bool dark;
  final Color page;
  final Color card;
  final Color text;
  final Color muted;
  final Color accent;
  final Color onAccent;

  /// 画面上盖多浓的页面底色，文字才看得清（生成时按像素算出）。
  final double veil;
  final bool scene;

  /// 苹果式控件：无描边的白卡片、灰底输入框、更大的圆角。
  final bool apple;

  /// 用户图片做背景时的配色：深浅跟着图片走，强调色尽量沿用当前主题。
  AppPalette forPhoto({required bool dark}) {
    final base = dark ? photoDark : photoLight;
    if (this.dark != dark) return base;
    return AppPalette(
      id: 'photo-$id',
      name: name,
      group: group,
      note: note,
      dark: dark,
      page: base.page,
      card: base.card,
      text: base.text,
      muted: base.muted,
      accent: accent,
      onAccent: onAccent,
      apple: apple,
    );
  }

  static const classicLight = AppPalette(
    id: 'classic-light',
    name: '墨青浅色',
    group: '经典配色',
    note: '纯色界面，没有画面',
    dark: false,
    page: Color(0xFFF6F5F1),
    card: Color(0xFFFFFEFC),
    text: Color(0xFF1F2624),
    muted: Color(0xFF4F5B57),
    accent: Color(0xFF0F766E),
    onAccent: Color(0xFFFFFFFF),
  );
  static const classicDark = AppPalette(
    id: 'classic-dark',
    name: '墨青深色',
    group: '经典配色',
    note: '纯色界面，没有画面',
    dark: true,
    page: Color(0xFF111817),
    card: Color(0xFF172321),
    text: Color(0xFFF3F7F4),
    muted: Color(0xFFC1D0C9),
    accent: Color(0xFF53C7BA),
    onAccent: Color(0xFF063F3A),
  );

  /// 占位项：按系统深浅色在上面两套之间切换。
  static const classicSystem = AppPalette(
    id: 'classic',
    name: '跟随系统',
    group: '经典配色',
    note: '随手机或电脑自动深浅',
    dark: false,
    page: Color(0xFFF6F5F1),
    card: Color(0xFFFFFEFC),
    text: Color(0xFF1F2624),
    muted: Color(0xFF4F5B57),
    accent: Color(0xFF0F766E),
    onAccent: Color(0xFFFFFFFF),
  );

  static const photoLight = AppPalette(
    id: 'photo-light',
    name: '浅色图片',
    group: '',
    note: '',
    dark: false,
    page: Color(0xFFF7F7F8),
    card: Color(0xFFFFFFFF),
    text: Color(0xFF17191C),
    muted: Color(0xFF494D54),
    accent: Color(0xFF0B5E57),
    onAccent: Color(0xFFFFFFFF),
  );
  static const photoDark = AppPalette(
    id: 'photo-dark',
    name: '深色图片',
    group: '',
    note: '',
    dark: true,
    page: Color(0xFF0E1012),
    card: Color(0xFF1B1E21),
    text: Color(0xFFF5F6F7),
    muted: Color(0xFFCDD2D6),
    accent: Color(0xFF7FD8CD),
    onAccent: Color(0xFF06302C),
  );

  /// 设置页的分类，八格排成整齐的行列。
  static const groups = [
    '苹果极简',
    '宇宙星空',
    '自然天气',
    '东方意境',
    '质感科技',
    '春夏节气',
    '秋冬节气',
    '经典配色',
  ];

  static const defaultId = 'galaxy';

  static const all = [
    ...scenePalettes,
    classicSystem,
    classicLight,
    classicDark,
  ];

  static AppPalette byId(String? id) => all.firstWhere(
    (palette) => palette.id == id,
    orElse: () => byId(defaultId),
  );
}
