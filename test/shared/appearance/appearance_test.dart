// 主题配色、背景图库与外观设置。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:creative_kb/core/db/app_setting_keys.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/platform/device_channel.dart';
import 'package:creative_kb/features/settings/providers/appearance_provider.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:creative_kb/features/settings/widgets/appearance_section.dart';
import 'package:creative_kb/shared/appearance/app_palette.dart';
import 'package:creative_kb/shared/appearance/photo_library.dart';
import 'package:creative_kb/shared/appearance/readable_veil.dart';
import 'package:creative_kb/shared/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Future<Uint8List> png(Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(color, BlendMode.src);
  final image = await recorder.endRecording().toImage(40, 60);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

class _Device extends DeviceChannel {
  LauncherIcon icon = LauncherIcon.pavilion;
  final launchStyles = <bool>[];

  @override
  Future<void> setLaunchStyle({required bool dark}) async =>
      launchStyles.add(dark);

  @override
  bool get supportsIcons => true;

  @override
  Future<LauncherIcon> currentIcon() async => icon;

  @override
  Future<void> useIcon(LauncherIcon icon) async => this.icon = icon;

  @override
  Future<bool> powerSaving() async => false;
}

void main() {
  test('主题标识不重复，都有分类；动态主题的画面文件齐全并已登记', () {
    final ids = AppPalette.all.map((palette) => palette.id).toList();
    expect(ids.toSet().length, ids.length);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final palette in AppPalette.all) {
      expect(AppPalette.groups, contains(palette.group), reason: palette.id);
      if (!palette.scene) continue;
      expect(File('assets/scenes/${palette.id}.webp').existsSync(), isTrue);
      expect(File('shaders/${palette.id}.frag').existsSync(), isTrue);
      expect(pubspec, contains('- shaders/${palette.id}.frag'));
    }
    expect(AppPalette.byId('不存在').id, AppPalette.defaultId);
  });

  test('每套主题的文字在页面与卡片上都看得清', () {
    for (final palette in [
      ...AppPalette.all,
      AppPalette.photoLight,
      AppPalette.photoDark,
    ]) {
      final scheme = AppTheme.of(palette).colorScheme;
      for (final (name, text, ground) in [
        ('正文', scheme.onSurface, scheme.surface),
        ('正文/页面', scheme.onSurface, palette.page),
        ('次要', scheme.onSurfaceVariant, scheme.surface),
        ('次要/页面', scheme.onSurfaceVariant, palette.page),
        ('强调', scheme.primary, scheme.surface),
        ('按钮', scheme.onPrimary, scheme.primary),
        ('选中', scheme.onPrimaryContainer, scheme.primaryContainer),
      ]) {
        expect(
          contrastRatio(text, ground),
          greaterThanOrEqualTo(4.5),
          reason: '${palette.id} $name',
        );
      }
    }
  });

  test('图片明暗判断与遮罩：纯色图只需淡淡一层，花哨的图要盖浓', () {
    final black = PictureTone.of(List.filled(100, Colors.black));
    expect(black.dark, isTrue);
    expect(black.veil, lessThan(0.3));
    final white = PictureTone.of(List.filled(100, Colors.white));
    expect(white.dark, isFalse);
    final mixed = PictureTone.of([
      ...List.filled(80, Colors.black),
      ...List.filled(20, Colors.white),
    ]);
    expect(mixed.dark, isTrue);
    expect(mixed.veil, greaterThan(0.6));
  });

  group('背景图库', () {
    late Directory root;
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() {
      root = Directory.systemTemp.createTempSync('ckb_photo_');
      db = AppDatabase.inMemory();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appDataDirProvider.overrideWith((ref) async => root),
          initialAppearanceProvider.overrideWithValue(const Appearance()),
        ],
      );
    });
    tearDown(() async {
      container.dispose();
      await db.close();
      root.deleteSync(recursive: true);
    });

    testWidgets('存入后原图删掉仍可用；关闭保留；删除后回到主题', (tester) async {
      await tester.runAsync(() async {
        final original = File(p.join(root.path, '相册.png'))
          ..writeAsBytesSync(await png(Colors.black));
        final controller = container.read(appearanceProvider.notifier);
        await controller.addPhoto(original.readAsBytesSync(), '相册.png');
        original.deleteSync();

        var look = container.read(appearanceProvider);
        expect(look.activePhoto, isNull, reason: '选图后等用户自己打开开关');
        await controller.setPhotoEnabled(true);
        look = container.read(appearanceProvider);
        expect(look.activePhoto!.file.existsSync(), isTrue);
        expect(look.paletteFor(Brightness.light).dark, isTrue);

        await controller.setPhotoEnabled(false);
        // 重新启动应用：开关与选择都还在。
        look = await Appearance.load(db, root);
        expect(look.activePhoto, isNull);
        expect(look.photo, isNotNull);
        await controller.setPhotoEnabled(true);
        look = await Appearance.load(db, root);
        expect(look.activePhoto!.name, look.photos.single.name);

        await controller.useTheme('ink');
        look = await Appearance.load(db, root);
        expect(look.themeId, 'ink');
        expect(look.activePhoto, isNull);
        expect(look.photos, hasLength(1));

        await controller.deletePhoto(look.photos.single);
        look = await Appearance.load(db, root);
        expect(look.photos, isEmpty);
        expect(look.photo, isNull);
      });
    });

    testWidgets('不是图片的文件被拒绝，不留残缺文件', (tester) async {
      await tester.runAsync(() async {
        final controller = container.read(appearanceProvider.notifier);
        await expectLater(
          controller.addPhoto(Uint8List.fromList([1, 2, 3]), 'a.jpg'),
          throwsA(anything),
        );
        expect(
          PhotoLibrary(Directory(p.join(root.path, 'backgrounds'))).list(),
          isEmpty,
        );
        expect(container.read(appearanceProvider).photoEnabled, isFalse);
      });
    });

    test('设置里的图片名含路径时不读取', () {
      final library = PhotoLibrary(root);
      expect(library.find('../1_d40.jpg'), isNull);
      expect(library.find(null), isNull);
    });
  });

  test('旧版选过深色的沿用经典深色，没选过的用动态主题', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    expect((await Appearance.load(db, null)).palette.scene, isTrue);
    await db.appSettingsDao.set(AppSettingKeys.themeMode, 'dark');
    expect((await Appearance.load(db, null)).themeId, 'classic-dark');
  });

  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.4), (900.0, 1.0)]) {
    testWidgets('外观页换主题、换图标 宽$width 字号$scale', (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final device = _Device();
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            initialAppearanceProvider.overrideWithValue(const Appearance()),
            deviceChannelProvider.overrideWithValue(device),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 2400),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Consumer(
                    builder: (context, r, _) {
                      ref = r;
                      return const AppearanceSection();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final group in AppPalette.groups) {
        await tester.tap(find.text(group));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: group);
      }
      await tester.tap(find.text('苹果极简'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-glass')));
      await tester.pumpAndSettle();
      expect(ref.read(appearanceProvider).themeId, 'glass');
      // 默认深色，换到浅色主题后下次启动用浅色底；明暗没变不重复通知。
      expect(device.launchStyles, [true, false]);
      await tester.tap(find.text('静态主题'));
      await tester.pumpAndSettle();
      expect(ref.read(appearanceProvider).moving, isFalse);

      final icon = find.byKey(const ValueKey('icon-Icon6'));
      await tester.ensureVisible(icon);
      await tester.tap(icon);
      await tester.pumpAndSettle();
      expect(device.icon, LauncherIcon.white);
      expect(find.textContaining('纯白简约」'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
