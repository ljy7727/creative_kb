// 用真实着色器给各主题的界面截图；只在 CREATIVE_KB_CAPTURE=true 时运行。
import 'package:creative_kb/app.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/features/settings/providers/appearance_provider.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:creative_kb/features/shell/shell_sidebar.dart';
import 'package:creative_kb/shared/appearance/app_palette.dart';
import 'package:creative_kb/shared/appearance/scene_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture.dart';
import 'sample_library.dart';

const _only = String.fromEnvironment('THEMES');

void main() {
  final boundaryKey = GlobalKey();
  sceneShadersEnabled = true;
  final ids = _only.isEmpty
      ? [for (final palette in AppPalette.all) palette.id]
      : _only.split(',');
  for (final id in ids) {
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      if (size.width > 700 && _only.isEmpty) continue;
      testWidgets('$id ${size.width.toInt()}', skip: !captureEnabled, (
        tester,
      ) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await loadCaptureFonts(tester);
        await seedSampleLibrary(db);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              startupUpdateProvider.overrideWith((ref) async => null),
              initialAppearanceProvider.overrideWithValue(
                Appearance(themeId: id, motion: false),
              ),
            ],
            child: RepaintBoundary(
              key: boundaryKey,
              child: const CreativeKbApp(),
            ),
          ),
        );
        Future<void> settle() async {
          for (var i = 0; i < 3; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 150)),
            );
            await tester.pump(const Duration(milliseconds: 300));
          }
        }

        await settle();
        await capture(tester, boundaryKey, 'theme-$id-${size.width.toInt()}');
        if (_only.isNotEmpty) {
          if (size.width > 700) {
            tester
                .widget<ShellSidebar>(find.byType(ShellSidebar))
                .onSelected(7);
          } else {
            final nav = find.byKey(const ValueKey('bottom-nav'));
            await tester.drag(nav, const Offset(-600, 0));
            await tester.pump(const Duration(seconds: 1));
            await tester.tap(
              find.descendant(of: nav, matching: find.text('设置')),
            );
          }
          await settle();
          await capture(
            tester,
            boundaryKey,
            'theme-$id-${size.width.toInt()}-settings',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
