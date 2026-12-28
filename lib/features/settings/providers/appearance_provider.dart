// 外观状态：主题、动态画面开关、自定义背景图。改动立即生效并写入 app_settings。
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/db/app_setting_keys.dart';
import '../../../core/db/database.dart';
import '../../../core/platform/device_channel.dart';
import '../../../shared/appearance/app_palette.dart';
import '../../../shared/appearance/photo_library.dart';
import 'settings_providers.dart';

class Appearance {
  const Appearance({
    this.themeId = AppPalette.defaultId,
    this.motion = true,
    this.photoEnabled = false,
    this.photo,
    this.photos = const [],
    this.powerSaving = false,
  });

  final String themeId;
  final bool motion;
  final bool photoEnabled;

  /// 上次选中的图片；[photoEnabled] 关闭时也保留。
  final BackgroundPhoto? photo;
  final List<BackgroundPhoto> photos;
  final bool powerSaving;

  AppPalette get palette => AppPalette.byId(themeId);
  BackgroundPhoto? get activePhoto => photoEnabled ? photo : null;
  bool get hasBackdrop => activePhoto != null || palette.scene;
  bool get moving => motion && !powerSaving;

  /// 实际使用的配色；只有「跟随系统」会随 [system] 变化。
  AppPalette paletteFor(Brightness system) {
    final photo = activePhoto;
    final base = themeId != AppPalette.classicSystem.id
        ? palette
        : system == Brightness.dark
        ? AppPalette.classicDark
        : AppPalette.classicLight;
    return photo == null ? base : base.forPhoto(dark: photo.dark);
  }

  Appearance copyWith({
    String? themeId,
    bool? motion,
    bool? photoEnabled,
    BackgroundPhoto? Function()? photo,
    List<BackgroundPhoto>? photos,
    bool? powerSaving,
  }) => Appearance(
    themeId: themeId ?? this.themeId,
    motion: motion ?? this.motion,
    photoEnabled: photoEnabled ?? this.photoEnabled,
    photo: photo == null ? this.photo : photo(),
    photos: photos ?? this.photos,
    powerSaving: powerSaving ?? this.powerSaving,
  );

  static Future<Appearance> load(AppDatabase db, Directory? dataDir) async {
    final values = await db.appSettingsDao.getAll();
    final library = dataDir == null
        ? null
        : PhotoLibrary(Directory(p.join(dataDir.path, PhotoLibrary.folder)));
    // 旧版明确选过浅色或深色的，沿用原来的样子。
    final legacy = switch (values[AppSettingKeys.themeMode]) {
      'light' => AppPalette.classicLight.id,
      'dark' => AppPalette.classicDark.id,
      _ => AppPalette.defaultId,
    };
    return Appearance(
      themeId: AppPalette.byId(values[AppSettingKeys.theme] ?? legacy).id,
      motion: values[AppSettingKeys.sceneMotion] != 'false',
      photoEnabled: values[AppSettingKeys.photoEnabled] == 'true',
      photo: library?.find(values[AppSettingKeys.photo]),
      photos: library?.list() ?? const [],
    );
  }
}

/// main 在第一帧之前读好的外观；为空时由控制器自己读。
final initialAppearanceProvider = Provider<Appearance?>((ref) => null);

final deviceChannelProvider = Provider<DeviceChannel>(
  (ref) => const DeviceChannel(),
);

final appearanceProvider = NotifierProvider<AppearanceController, Appearance>(
  AppearanceController.new,
);

class AppearanceController extends Notifier<Appearance> {
  @override
  Appearance build() {
    final initial = ref.watch(initialAppearanceProvider);
    final lifecycle = AppLifecycleListener(onResume: _checkPower);
    ref.onDispose(lifecycle.dispose);
    bool? launchDark;
    listenSelf((_, next) {
      final dark = next
          .paletteFor(
            WidgetsBinding.instance.platformDispatcher.platformBrightness,
          )
          .dark;
      if (dark == launchDark) return;
      launchDark = dark;
      ref.read(deviceChannelProvider).setLaunchStyle(dark: dark);
    });
    if (initial == null) _load();
    _checkPower();
    return initial ?? const Appearance();
  }

  Future<void> _load() async {
    final db = ref.read(settingsDbProvider);
    if (db == null) return;
    final dir = await ref.read(appDataDirProvider.future);
    final loaded = await Appearance.load(db, dir);
    if (ref.mounted) state = loaded.copyWith(powerSaving: state.powerSaving);
  }

  Future<void> _checkPower() async {
    final saving = await ref.read(deviceChannelProvider).powerSaving();
    if (ref.mounted && saving != state.powerSaving) {
      state = state.copyWith(powerSaving: saving);
    }
  }

  Future<void> _save(String key, String value) async =>
      ref.read(settingsDbProvider)?.appSettingsDao.set(key, value);

  Future<PhotoLibrary> _library() async {
    final dir = await ref.read(appDataDirProvider.future);
    if (dir == null) throw StateError('数据目录不可用');
    return PhotoLibrary(Directory(p.join(dir.path, PhotoLibrary.folder)));
  }

  /// 选主题的同时收起背景图，否则看不到变化；图片仍然保留。
  Future<void> useTheme(String id) async {
    state = state.copyWith(themeId: id, photoEnabled: false);
    await _save(AppSettingKeys.theme, id);
    await _save(AppSettingKeys.photoEnabled, 'false');
  }

  Future<void> setMotion(bool on) async {
    state = state.copyWith(motion: on);
    await _save(AppSettingKeys.sceneMotion, '$on');
  }

  Future<void> setPhotoEnabled(bool on) async {
    final photo = state.photo ?? state.photos.firstOrNull;
    state = state.copyWith(photoEnabled: on, photo: () => photo);
    await _save(AppSettingKeys.photoEnabled, '$on');
    if (on && photo != null) await _save(AppSettingKeys.photo, photo.name);
  }

  Future<void> usePhoto(BackgroundPhoto photo) async {
    state = state.copyWith(photoEnabled: true, photo: () => photo);
    await _save(AppSettingKeys.photo, photo.name);
    await _save(AppSettingKeys.photoEnabled, 'true');
  }

  /// 把图片存进应用并选中；开关保持原样，由用户决定何时启用。
  /// 格式不支持时抛异常。
  Future<void> addPhoto(Uint8List bytes, String name) async {
    final library = await _library();
    final photo = await library.add(bytes, name);
    state = state.copyWith(photos: library.list(), photo: () => photo);
    await _save(AppSettingKeys.photo, photo.name);
  }

  Future<void> deletePhoto(BackgroundPhoto photo) async {
    final library = await _library();
    final using = state.photo?.name == photo.name;
    if (using) {
      // 删掉正在用的图片就回到主题，不自动换成另一张。
      state = state.copyWith(photoEnabled: false, photo: () => null);
      await _save(AppSettingKeys.photoEnabled, 'false');
      await _save(AppSettingKeys.photo, '');
    }
    await library.delete(photo);
    state = state.copyWith(photos: library.list());
  }
}
