import 'dart:io';
import 'dart:ui' as ui;

import 'package:creative_kb/app.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:creative_kb/features/shell/app_shell.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sample_library.dart';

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

  for (final size in [
    const Size(1440, 960),
    const Size(900, 600),
    const Size(390, 844),
    const Size(320, 568),
  ]) {
    testWidgets('八模块布局与资料筛选 ${size.width}x${size.height}', (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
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
      await db.fragmentsDao.add(
        FragmentsCompanion.insert(
          source: FragmentSource.manual,
          rawText: '雨停后，城墙上的灯一盏接一盏亮起。守夜人发现了旧时代的地图。',
          title: const Value('雨夜里的旧地图'),
        ),
      );
      await db.kbCategoriesDao.ensurePath('仙侠设定/势力宗门');
      await db.kbCategoriesDao.ensurePath('历史/官职');
      await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(
          entryName: '青云宗',
          categoryPath: '仙侠设定/势力宗门',
          summary: const Value('山门由护山大阵守护，门下设有掌门、长老与内外门弟子。'),
          contentMd: const Value('## 宗门组织\n以传承功法与护山大阵维系宗门。'),
        ),
      );
      await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(
          entryName: '翰林学士',
          categoryPath: '历史/官职',
          summary: const Value('供人物设定与历史写作参考。'),
        ),
      );
      await seedSampleLibrary(db);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            startupUpdateProvider.overrideWith((ref) async => null),
          ],
          child: RepaintBoundary(
            key: boundaryKey,
            child: const CreativeKbApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final suffix = '${size.width.toInt()}';
      await screenshot(tester, 'workspace-inspiration-$suffix');
      expect(tester.takeException(), isNull);

      Future<void> select(int index) async {
        if (size.width >= 700) {
          final rail = tester.widget<NavigationRail>(
            find.byType(NavigationRail),
          );
          rail.onDestinationSelected!(index);
        } else if (index < 3) {
          await tester.tap(find.text(['灵感', '提示词', '资料库'][index]).last);
        } else {
          final nav = find.byKey(const ValueKey('bottom-nav'));
          final label = find
              .descendant(of: nav, matching: find.byType(InkWell))
              .last;
          await tester.tap(label);
          await tester.pumpAndSettle();
          final destination = find
              .text(['灵感', '提示词', '资料库', '书籍', '备忘录', '密码本', '用量', '设置'][index])
              .last;
          await tester.ensureVisible(destination);
          await tester.pumpAndSettle();
          await tester.tap(destination);
        }
        await tester.pumpAndSettle();
        if (size.width < 700 && index >= 3) {
          expect(find.byType(BottomSheet), findsNothing);
        }
      }

      const names = [
        'inspiration', 'prompts', 'library', 'books', //
        'memos', 'passwords', 'usage', 'settings',
      ];
      for (var index = 1; index < 8; index++) {
        await select(index);
        if (index != 2) {
          await screenshot(tester, 'workspace-${names[index]}-$suffix');
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'module $index at $size must fit',
        );
        if (index == 2) {
          expect(find.text('青云宗'), findsOneWidget);
          await screenshot(tester, 'workspace-library-$suffix');
          await tester.enterText(
            find.widgetWithText(TextField, '快速筛选名称、摘要、正文或标签'),
            '护山大阵',
          );
          await tester.pumpAndSettle();
          expect(find.text('青云宗'), findsOneWidget);
          expect(find.text('翰林学士'), findsNothing);
        }
      }
      expect(find.byType(AppShell), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
