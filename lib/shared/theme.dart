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
  static const touchTarget = 44.0;
  static const radiusChart = 4.0;
  static const radiusSmall = 8.0;
  static const radiusControl = 10.0;
  static const radiusMedium = 14.0;
  static const radiusLarge = 16.0;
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

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness)
        .copyWith(
          primary: isDark ? const Color(0xFF53C7BA) : seed,
          onPrimary: isDark ? const Color(0xFF063F3A) : Colors.white,
          primaryContainer: isDark
              ? const Color(0xFF0C4A43)
              : const Color(0xFFCFF4ED),
          onPrimaryContainer: isDark
              ? const Color(0xFFB6F2E8)
              : const Color(0xFF063F3A),
          secondaryContainer: isDark
              ? const Color(0xFF0C4A43)
              : const Color(0xFFCFF4ED),
          onSecondaryContainer: isDark
              ? const Color(0xFFB6F2E8)
              : const Color(0xFF063F3A),
          surface: isDark ? const Color(0xFF172321) : const Color(0xFFFFFDF8),
          surfaceContainerLowest: isDark
              ? const Color(0xFF111817)
              : const Color(0xFFF7F5EF),
          surfaceContainerLow: isDark ? const Color(0xFF1D2B28) : Colors.white,
          surfaceContainer: isDark
              ? const Color(0xFF223531)
              : const Color(0xFFE9ECE7),
          onSurface: isDark ? const Color(0xFFF3F7F4) : const Color(0xFF1A2422),
          onSurfaceVariant: isDark
              ? const Color(0xFFC1D0C9)
              : const Color(0xFF465450),
          outlineVariant: isDark
              ? const Color(0xFF31463F)
              : const Color(0xFFD1DBD5),
          outline: isDark ? const Color(0xFF617A71) : const Color(0xFF7D8F88),
          error: isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
        );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: 'Microsoft YaHei',
      fontFamilyFallback: const ['Noto Sans CJK SC', 'sans-serif'],
    );
    final text = base.textTheme;
    final textTheme = text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(
        fontSize: 24,
        height: 32 / 24,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 22,
        height: 30 / 22,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontSize: 18,
        height: 26 / 18,
        fontWeight: FontWeight.w700,
      ),
      titleSmall: text.titleSmall?.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w600,
      ),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 22 / 14),
      bodySmall: text.bodySmall?.copyWith(
        fontSize: 12,
        height: 18 / 12,
        color: isDark ? textTertiaryDark : textTertiaryLight,
      ),
      labelSmall: text.labelSmall?.copyWith(
        fontSize: 11,
        height: 16 / 11,
        fontWeight: FontWeight.w500,
        color: isDark ? textTertiaryDark : textTertiaryLight,
      ),
      labelMedium: text.labelMedium?.copyWith(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
      ),
      labelLarge: text.labelLarge?.copyWith(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
      ),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: controlCorners,
      borderSide: BorderSide(color: scheme.outline),
    );

    return base.copyWith(
      textTheme: textTheme,
      cardColor: scheme.surface,
      popupMenuTheme: PopupMenuThemeData(color: scheme.surfaceContainerLow),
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
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: sectionGap,
          vertical: smallGap,
        ),
        iconColor: scheme.onSurfaceVariant,
        selectedTileColor: scheme.primaryContainer,
        selectedColor: scheme.onPrimaryContainer,
        titleTextStyle: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        shape: const RoundedRectangleBorder(borderRadius: controlCorners),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 2),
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
          minimumSize: const Size(touchTarget, touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: panelGap),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(touchTarget, touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: panelGap),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          side: BorderSide(color: scheme.outline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(touchTarget, touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: panelGap),
          shape: const RoundedRectangleBorder(borderRadius: controlCorners),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(touchTarget),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
        backgroundColor: scheme.surfaceContainerLow,
        labelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: controlGap,
          vertical: smallGap,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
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
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: controlCorners,
        ),
        selectedIconTheme: IconThemeData(
          color: scheme.onSecondaryContainer,
          size: 22,
        ),
        unselectedIconTheme: IconThemeData(
          color: scheme.onSurfaceVariant,
          size: 22,
        ),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        labelType: NavigationRailLabelType.all,
        minWidth: 64,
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
