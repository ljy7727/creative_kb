import 'package:flutter/material.dart';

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
  static const pillCorners = BorderRadius.all(Radius.circular(radiusPill));
  static const controlCorners = BorderRadius.all(
    Radius.circular(radiusControl),
  );

  static Color tertiaryTextColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? textTertiaryDark
      : textTertiaryLight;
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

  static EdgeInsets scrollPadding(BuildContext context) => listPadding.copyWith(
    top: sectionGap,
    bottom: gutter + MediaQuery.viewInsetsOf(context).bottom,
  );

  static ThemeData light({bool dense = false}) =>
      _build(Brightness.light, dense);
  static ThemeData dark({bool dense = false}) => _build(Brightness.dark, dense);

  static ThemeData _build(Brightness brightness, bool dense) {
    final target = dense ? denseTarget : touchTarget;
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness)
        .copyWith(
          primary: isDark ? const Color(0xFF53C7BA) : seed,
          onPrimary: isDark ? const Color(0xFF063F3A) : Colors.white,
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
          surface: isDark ? const Color(0xFF172321) : const Color(0xFFFFFEFC),
          surfaceContainerLowest: isDark
              ? const Color(0xFF111817)
              : const Color(0xFFF6F5F1),
          surfaceContainerLow: isDark ? const Color(0xFF1D2B28) : Colors.white,
          surfaceContainer: isDark
              ? const Color(0xFF223531)
              : const Color(0xFFEEEDE7),
          onSurface: isDark ? const Color(0xFFF3F7F4) : const Color(0xFF1F2624),
          onSurfaceVariant: isDark
              ? const Color(0xFFC1D0C9)
              : const Color(0xFF4F5B57),
          outlineVariant: isDark
              ? const Color(0xFF2B3D38)
              : const Color(0xFFE1E1DA),
          outline: isDark ? const Color(0xFF4A6058) : const Color(0xFFB3BAB4),
          error: isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
        );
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
        color: isDark ? textTertiaryDark : textTertiaryLight,
      ),
      labelSmall: text.labelSmall?.copyWith(
        fontSize: 12,
        height: 17 / 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: isDark ? textTertiaryDark : textTertiaryLight,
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
      borderSide: BorderSide(color: scheme.outline),
    );

    return base.copyWith(
      textTheme: textTheme,
      cardColor: scheme.surface,
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLow,
        textStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
        shape: const RoundedRectangleBorder(borderRadius: controlCorners),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
      ),
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: cardCorners,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLowest,
        foregroundColor: scheme.onSurface,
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
        fillColor: scheme.surface,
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
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? textTertiaryDark : textTertiaryLight,
        ),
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
          side: BorderSide(color: scheme.outline),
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
        side: BorderSide(color: scheme.outlineVariant),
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
