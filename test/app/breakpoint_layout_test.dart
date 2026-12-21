// 断点边界与深色主题：各宽度临界值两侧、手机键盘弹出时，八个模块均不得溢出。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:creative_kb/app.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sample_library.dart';

const _digits = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
];

void main() {
  const capture = bool.fromEnvironment('CREATIVE_KB_CAPTURE');
  final boundaryKey = GlobalKey();

  Future<void> screenshot(WidgetTester tester, String name) async {
    if (!capture) return;
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final output = File('build/test_screenshots/$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  const cases = <(Size, ThemeMode, double)>[
    (Size(1100, 700), ThemeMode.light, 0),
    (Size(1099, 700), ThemeMode.dark, 0),
    (Size(900, 600), ThemeMode.dark, 0),
    (Size(899, 600), ThemeMode.light, 0),
    (Size(700, 600), ThemeMode.dark, 0),
    (Size(699, 800), ThemeMode.light, 0),
    (Size(1440, 960), ThemeMode.dark, 0),
    (Size(390, 844), ThemeMode.dark, 0),
    (Size(390, 844), ThemeMode.light, 320), // 手机键盘弹出
    (Size(320, 568), ThemeMode.dark, 260),
  ];

  for (final (size, mode, keyboard) in cases) {
    final label =
        '${size.width.toInt()}x${size.height.toInt()} ${mode.name}'
        '${keyboard > 0 ? ' 键盘' : ''}';
    testWidgets('八模块不溢出 $label', (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      if (keyboard > 0) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      }
      addTearDown(tester.view.reset);
      if (capture) {
        await tester.runAsync(() async {
          final font = File('C:/Windows/Fonts/msyh.ttc');
          if (await font.exists()) {
            final loader = FontLoader('Microsoft YaHei')
              ..addFont(
                Future.value(ByteData.sublistView(await font.readAsBytes())),
              );
            await loader.load();
          }
          final icons = File(
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
          );
          if (await icons.exists()) {
            final loader = FontLoader('MaterialIcons')
              ..addFont(
                Future.value(ByteData.sublistView(await icons.readAsBytes())),
              );
            await loader.load();
          }
        });
      }
      await seedSampleLibrary(db);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            startupUpdateProvider.overrideWith((ref) async => null),
            themeModeProvider.overrideWith((ref) => Stream.value(mode)),
          ],
          child: RepaintBoundary(
            key: boundaryKey,
            child: const CreativeKbApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var index = 0; index < 8; index++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(_digits[index]);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '模块 ${index + 1}');
        if (mode == ThemeMode.dark && keyboard == 0) {
          await screenshot(
            tester,
            'dark-${index + 1}-${size.width.toInt()}x${size.height.toInt()}',
          );
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
