import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router.dart';
import 'features/fragments/pages/fragment_detail_page.dart';
import 'features/kb/pages/kb_entry_detail_page.dart';
import 'features/kb/pages/kb_ingest_wizard_page.dart';
import 'features/kb/pages/kb_search_page.dart';
import 'features/kb/providers/kb_providers.dart';
import 'features/prompts/pages/prompt_detail_page.dart';
import 'features/prompts/pages/prompt_generate_page.dart';
import 'features/prompts/pages/prompt_optimize_page.dart';
import 'features/settings/providers/appearance_provider.dart';
import 'features/shell/app_shell.dart';
import 'shared/appearance/app_backdrop.dart';
import 'shared/breakpoints.dart';
import 'shared/theme.dart';

/// 应用根：主题与背景（见 features/settings/providers/appearance_provider.dart）+ 中文本地化 + 响应式导航壳。
class CreativeKbApp extends ConsumerWidget {
  const CreativeKbApp({super.key});

  /// 品牌种子色（v0.7 视觉系统见 shared/theme.dart）。
  static const seedColor = AppTheme.seed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 启动即注册向量化处理器，上次未跑完的任务可自动继续。
    ref.watch(kbQueueBridgeProvider);
    final look = ref.watch(appearanceProvider);
    return MaterialApp(
      title: '藏墨阁',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(
        look.paletteFor(Brightness.light),
        backdrop: look.hasBackdrop,
      ),
      darkTheme: AppTheme.of(
        look.paletteFor(Brightness.dark),
        backdrop: look.hasBackdrop,
      ),
      themeMode: ThemeMode.system,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh')],
      locale: const Locale('zh'),
      onGenerateRoute: onGenerateRoute,
      builder: (context, child) {
        final palette = look.paletteFor(
          MediaQuery.platformBrightnessOf(context),
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlayStyle(palette.dark),
          child: AppBackdrop(
            palette: palette,
            photo: look.activePhoto,
            moving: look.moving,
            // 桌面宽度用鼠标操作，控件收紧；窄屏保持触屏尺寸。
            child: MediaQuery.sizeOf(context).width < AppBreakpoints.labeledMin
                ? child!
                : Theme(
                    data: AppTheme.of(
                      palette,
                      dense: true,
                      backdrop: look.hasBackdrop,
                    ),
                    child: child!,
                  ),
          ),
        );
      },
      home: const AppShell(),
    );
  }
}

/// 命名路由 → 真实页面接线。
/// 参数约定见 [RouteArgs]；参数不合法走 [ArgumentError]（开发期即暴露）。
Route<dynamic>? onGenerateRoute(RouteSettings settings) {
  switch (settings.name) {
    case RoutePaths.fragmentDetail:
      return _materialRoute(
        settings,
        FragmentDetailPage.fromSettings(settings),
      );
    case RoutePaths.promptDetail:
      return _materialRoute(
        settings,
        PromptDetailPage.fromRouteSettings(settings),
      );
    case RoutePaths.promptGenerate:
      return _materialRoute(
        settings,
        PromptGeneratePage.fromRouteSettings(settings),
      );
    case RoutePaths.promptOptimize:
      return _materialRoute(
        settings,
        PromptOptimizePage.fromRouteSettings(settings),
      );
    case RoutePaths.kbEntryDetail:
      return _materialRoute(
        settings,
        KbEntryDetailPage(entryId: intArg(settings, RouteArgs.entryId)),
      );
    case RoutePaths.kbIngest:
      return _materialRoute(
        settings,
        KbIngestWizardPage(
          fragmentId: intArgOrNull(settings, RouteArgs.fragmentId),
          initialText: stringArgOrNull(settings, RouteArgs.initialText),
        ),
      );
    case RoutePaths.kbSearch:
      return _materialRoute(settings, const KbSearchPage());
  }
  return null;
}

MaterialPageRoute<void> _materialRoute(RouteSettings settings, Widget page) =>
    MaterialPageRoute<void>(settings: settings, builder: (_) => page);
