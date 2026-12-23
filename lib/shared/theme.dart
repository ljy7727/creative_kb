import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'appearance/app_backdrop.dart';
import 'appearance/app_palette.dart';

abstract final class AppTheme {
  static const seed = Color(0xFF0F766E);
  static const textTertiaryDark = Color(0xFF8FA099);
  static const viewerForeground = Colors.white;
  static const viewerBackground = Colors.black;
  static const textTertiaryLight = Color(0xFF5F6C67);

  static const tinyGap = 2.0;
  static const smallGap = 4.0;
  static const controlGap = 8.0;
  static const panelGap = 12.0;
  static const sectionGap = 16.0;
  static const inset = 20.0;
  static const gutter = 24.0;
  static const largeGap = 32.0;
  static const readerGap = 40.0;
  static const dialogInset = 48.0;
  static const readerPadding = EdgeInsets.fromLTRB(
    inset,
    panelGap,
    inset,
    readerGap,
  );
  static const actionPadding = EdgeInsets.only(right: panelGap, left: smallGap);

  /// 触屏布局的最小点按高度；桌面布局用鼠标，控件收紧到 [denseTarget]。
  static const touchTarget = 44.0;
  static const denseTarget = 36.0;
  static const radiusChart = 4.0;
  static const radiusSmall = 6.0;
  static const radiusControl = 8.0;
  static const radiusMedium = 12.0;
  static const radiusLarge = 14.0;
  static const radiusPill = 999.0;
  static const pagePadding = EdgeInsets.all(sectionGap);
  static const compactPagePadding = EdgeInsets.all(panelGap);
  static const listPadding = EdgeInsets.fromLTRB(
    sectionGap,
    0,
    sectionGap,
    gutter,
  );
  static const toolbarPadding = EdgeInsets.fromLTRB(
    sectionGap,
    panelGap,
    sectionGap,
    panelGap,
  );
  static const badgePadding = EdgeInsets.symmetric(
    horizontal: controlGap,
    vertical: 2,
  );
  static const popupPadding = EdgeInsets.fromLTRB(
    sectionGap,
    0,
    sectionGap,
    sectionGap,
  );

  /// 弹窗与表单的统一宽度。
  static const formWidth = 760.0;

  static const navigationIndicatorPadding = EdgeInsets.symmetric(
    horizontal: panelGap,
    vertical: smallGap,
  );
  static const shortcutPadding = EdgeInsets.symmetric(
    horizontal: controlGap,
    vertical: tinyGap,
  );
  static const cardCorners = BorderRadius.all(Radius.circular(radiusMedium));
  static const panelCorners = BorderRadius.all(Radius.circular(radiusLarge));
  static const appleCorners = BorderRadius.all(Radius.circular(18));
  static const pillCorners = BorderRadius.all(Radius.circular(radiusPill));
  static const controlCorners = BorderRadius.all(
    Radius.circular(radiusControl),
  );

  static Color tertiaryTextColor(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall!.color!;
  static Color success(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF65D6A0)
      : const Color(0xFF2E7D32);
  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFFFB95E)
      : const Color(0xFFA85B00);

  static List<Color> chartPalette(BuildContext context) => [
    Theme.of(context).colorScheme.primary,
    Theme.of(context).colorScheme.tertiary,
    warning(context),
    Theme.of(context).colorScheme.error,
    success(context),
    if (Theme.of(context).brightness == Brightness.dark) ...const [
      Color(0xFF99BFFC),
      Color(0xFFE6ABE8),
      Color(0xFFD6BFA8),
    ] else ...const [Color(0xFF3369AA), Color(0xFF854B91), Color(0xFF715641)],
  ];

  /// 状态栏图标的深浅；页面透明时系统猜不出来，必须写明。
  static SystemUiOverlayStyle overlayStyle(bool dark) =>
      (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
      );

  static EdgeInsets scrollPadding(BuildContext context) => listPadding.copyWith(
    top: sectionGap,
    bottom: gutter + MediaQuery.viewInsetsOf(context).bottom,
  );

  static ThemeData light({bool dense = false}) =>
      of(AppPalette.classicLight, dense: dense);
  static ThemeData dark({bool dense = false}) =>
      of(AppPalette.classicDark, dense: dense);

  static final _built = <(String, bool, bool), ThemeData>{};

  /// 某套主题的界面样式。[backdrop] 表示页面下面铺着画面或图片：
  /// 页面底色改为透明，卡片隐约透出背景。
  static ThemeData of(
    AppPalette palette, {
    bool dense = false,
    bool backdrop = false,
  }) => _built.putIfAbsent((
    palette.id,
    dense,
    backdrop,
  ), () => _build(palette, dense, backdrop));

  /// 经典配色手工调过的色值；其他主题从页面、卡片、文字、强调色推出来。
  static ColorScheme _scheme(AppPalette palette) {
    final isDark = palette.dark;
    final base = ColorScheme.fromSeed(
      seedColor: palette.accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
    );
    if (palette.id.startsWith('classic')) {
      return base.copyWith(
        primary: palette.accent,
        onPrimary: palette.onAccent,
        primaryContainer: isDark
            ? const Color(0xFF0C4A43)
            : const Color(0xFFDDF0EB),
        onPrimaryContainer: isDark
            ? const Color(0xFFB6F2E8)
            : const Color(0xFF0B4A44),
        secondaryContainer: isDark
            ? const Color(0xFF0C4A43)
            : const Color(0xFFDDF0EB),
        onSecondaryContainer: isDark
            ? const Color(0xFFB6F2E8)
            : const Color(0xFF0B4A44),
        surface: palette.card,
        surfaceContainerLowest: palette.page,
        surfaceContainerLow: isDark ? const Color(0xFF1D2B28) : Colors.white,
        surfaceContainer: isDark
            ? const Color(0xFF223531)
            : const Color(0xFFEEEDE7),
        onSurface: palette.text,
        onSurfaceVariant: palette.muted,
        outlineVariant: isDark
            ? const Color(0xFF2B3D38)
            : const Color(0xFFE1E1DA),
        outline: isDark ? const Color(0xFF4A6058) : const Color(0xFFB3BAB4),
        error: isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
      );
    }
    Color blend(Color from, Color to, double amount) =>
        Color.lerp(from, to, amount)!;
    final container = blend(palette.card, palette.accent, isDark ? 0.24 : 0.13);
    final onContainer = blend(palette.accent, palette.text, 0.45);
    return base.copyWith(
      primary: palette.accent,
      onPrimary: palette.onAccent,
      primaryContainer: container,
      onPrimaryContainer: onContainer,
      secondaryContainer: container,
      onSecondaryContainer: onContainer,
      tertiary: blend(palette.accent, palette.muted, 0.5),
      surface: palette.card,
      surfaceContainerLowest: palette.page,
      surfaceContainerLow: isDark
          ? blend(palette.card, Colors.white, 0.03)
          : palette.card,
      surfaceContainer: blend(palette.card, palette.text, isDark ? 0.07 : 0.05),
      surfaceContainerHigh: blend(palette.card, palette.text, 0.08),
      surfaceContainerHighest: blend(palette.card, palette.text, 0.11),
      onSurface: palette.text,
      onSurfaceVariant: palette.muted,
      outlineVariant: blend(palette.card, palette.text, isDark ? 0.15 : 0.12),
      outline: blend(palette.card, palette.text, isDark ? 0.34 : 0.3),
      error: isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
      surfaceTint: Colors.transparent,
    );
  }

  static ThemeData _build(AppPalette palette, bool dense, bool backdrop) {
    final target = dense ? denseTarget : touchTarget;
    final isDark = palette.dark;
    final apple = palette.apple;
    final scheme = _scheme(palette);
    final classic = palette.id.startsWith('classic');
    final faint = !classic
        ? palette.muted
        : isDark
        ? textTertiaryDark
        : textTertiaryLight;
    final surfaces = AppSurfaces(
      // 遮罩已保证文字清楚，卡片可以放心透出画面。
      card: scheme.surface.withValues(
        alpha: !backdrop
            ? 1
            : apple
            ? 0.78
            : 0.64,
      ),
      bar: (backdrop ? scheme.surface : scheme.surfaceContainerLowest)
          .withValues(alpha: backdrop ? 0.92 : 1),
      sidebar: (backdrop ? scheme.surface : scheme.surfaceContainer).withValues(
        alpha: backdrop ? 0.8 : 1,
      ),
      cardShape: RoundedRectangleBorder(
        borderRadius: apple ? appleCorners : cardCorners,
        side: apple
            ? BorderSide.none
            : BorderSide(
                color: backdrop
                    ? scheme.onSurface.withValues(alpha: 0.12)
                    : scheme.outlineVariant,
              ),
      ),
    );
    final fieldColor = apple
        ? Color.lerp(palette.card, palette.text, 0.07)!
        : scheme.surface.withValues(alpha: backdrop ? 0.86 : 1);
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      materialTapTargetSize: dense
          ? MaterialTapTargetSize.shrinkWrap
          : MaterialTapTargetSize.padded,
      fontFamily: 'Microsoft YaHei',
      fontFamilyFallback: const ['Noto Sans CJK SC', 'sans-serif'],
    );
    final text = base.textTheme;
    final textTheme = text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(
        fontSize: 22,
        height: 30 / 22,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 20,
        height: 28 / 20,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w700,
      ),
      titleSmall: text.titleSmall?.copyWith(
        fontSize: 14,
        height: 22 / 14,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 15, height: 26 / 15),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 22 / 14),
      bodySmall: text.bodySmall?.copyWith(
        fontSize: 12.5,
        height: 19 / 12.5,
        color: faint,
      ),
      labelSmall: text.labelSmall?.copyWith(
        fontSize: 12,
        height: 17 / 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: faint,
      ),
      labelMedium: text.labelMedium?.copyWith(
        fontSize: 12.5,
        height: 18 / 12.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      labelLarge: text.labelLarge?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: controlCorners,
      borderSide: apple ? BorderSide.none : BorderSide(color: scheme.outline),
    );

    return base.copyWith(
      textTheme: textTheme,
      extensions: [surfaces],
      cardColor: surfaces.card,
      pageTransitionsTheme: backdrop
          ? const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: FadeThroughTransitions(),
                TargetPlatform.windows: FadeThroughTransitions(),
              },
            )
          : null,
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLow,
        textStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
        shape: const RoundedRectangleBorder(borderRadius: controlCorners),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
      ),
      scaffoldBackgroundColor: backdrop
          ? Colors.transparent
          : scheme.surfaceContainerLowest,
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: surfaces.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: surfaces.cardShape,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: backdrop
            ? Colors.transparent
            : scheme.surfaceContainerLowest,
        foregroundColor: scheme.onSurface,
        systemOverlayStyle: overlayStyle(isDark),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        toolbarHeight: dense ? 52 : 56,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          color: scheme.onSurface,
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: panelGap),
        minVerticalPadding: dense ? 6 : 10,
        minTileHeight: dense ? 36 : 48,
        horizontalTitleGap: 10,
        minLeadingWidth: 20,
        iconColor: scheme.onSurfaceVariant,
        selectedTileColor: scheme.primaryContainer,
        selectedColor: scheme.onPrimaryContainer,
        titleTextStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        shape: const RoundedRectangleBorder(borderRadius: controlCorners),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldColor,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: dense ? 9 : 12,
        ),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        prefixIconConstraints: BoxConstraints(
          minWidth: 38,
          minHeight: dense ? 34 : 40,
        ),
        suffixIconConstraints: BoxConstraints(
          minWidth: 38,
          minHeight: dense ? 34 : 40,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: faint),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(target, target),
          iconSize: 18,
          tapTargetSize: dense ? MaterialTapTargetSize.shrinkWrap : null,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(target, target),
          iconSize: 18,
          tapTargetSize: dense ? MaterialTapTargetSize.shrinkWrap : null,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          side: apple ? BorderSide.none : BorderSide(color: scheme.outline),
          backgroundColor: apple || backdrop ? fieldColor : null,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(target, target),
          iconSize: 18,
          tapTargetSize: dense ? MaterialTapTargetSize.shrinkWrap : null,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: Size.square(target),
          iconSize: 20,
          padding: EdgeInsets.zero,
          tapTargetSize: dense ? MaterialTapTargetSize.shrinkWrap : null,
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const RoundedRectangleBorder(borderRadius: controlCorners),
        side: apple
            ? BorderSide.none
            : BorderSide(color: scheme.outlineVariant),
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: scheme.primaryContainer,
        showCheckmark: false,
        labelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onPrimaryContainer,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
        padding: EdgeInsets.symmetric(
          horizontal: smallGap,
          vertical: dense ? 3 : 6,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          color: scheme.onSurface,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
        ),
        shape: const RoundedRectangleBorder(borderRadius: panelCorners),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: const RoundedRectangleBorder(borderRadius: controlCorners),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          textStyle: textTheme.labelLarge,
          minimumSize: Size(0, target),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          side: BorderSide(color: scheme.outline),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: scheme.onSurfaceVariant, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        materialTapTargetSize: dense ? MaterialTapTargetSize.shrinkWrap : null,
        visualDensity: dense ? VisualDensity.compact : null,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbColor: WidgetStatePropertyAll(
          scheme.onSurfaceVariant.withValues(alpha: 0.35),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
    );
  }
}

/// 会透出背景的几处底色与卡片外形，随主题变化。
class AppSurfaces extends ThemeExtension<AppSurfaces> {
  const AppSurfaces({
    required this.card,
    required this.bar,
    required this.sidebar,
    required this.cardShape,
  });

  /// 卡片与分栏面板。
  final Color card;

  /// 手机底部导航，要比卡片更实。
  final Color bar;
  final Color sidebar;
  final RoundedRectangleBorder cardShape;

  static AppSurfaces of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppSurfaces>() ??
        AppSurfaces(
          card: theme.colorScheme.surface,
          bar: theme.colorScheme.surfaceContainerLowest,
          sidebar: theme.colorScheme.surfaceContainer,
          cardShape: RoundedRectangleBorder(
            borderRadius: AppTheme.cardCorners,
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        );
  }

  @override
  AppSurfaces copyWith() => this;

  @override
  AppSurfaces lerp(AppSurfaces? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
