import 'dart:io';

import 'package:flutter/services.dart';

/// 桌面图标：`id` 对应安卓清单里的入口名，发布后不能删除或改名。
enum LauncherIcon {
  pavilion('MainActivity', '月下墨阁'),
  drop('Icon2', '一滴墨'),
  seal('Icon3', '朱印'),
  brush('Icon4', '墨圈毛笔'),
  book('Icon5', '星夜书卷'),
  white('Icon6', '纯白简约'),
  gate('Icon7', '月洞门'),
  nib('Icon8', '金色笔尖');

  const LauncherIcon(this.id, this.label);

  final String id;
  final String label;
  String get asset => 'assets/icons/${index + 1}.webp';
}

/// 与安卓端的少量交互：换桌面图标、启动画面明暗、查询省电模式。其他平台一律不可用。
class DeviceChannel {
  const DeviceChannel();

  static const _channel = MethodChannel('creative_kb/device');

  bool get supportsIcons => Platform.isAndroid;

  Future<LauncherIcon> currentIcon() async {
    final id = await _channel.invokeMethod<String>('currentIcon');
    return LauncherIcon.values.firstWhere(
      (icon) => icon.id == id,
      orElse: () => LauncherIcon.pavilion,
    );
  }

  Future<void> useIcon(LauncherIcon icon) =>
      _channel.invokeMethod<void>('useIcon', icon.id);

  /// 下次启动时的底色跟着主题明暗走（安卓 12 起有效）。
  Future<void> setLaunchStyle({required bool dark}) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('launchStyle', dark ? 'dark' : 'light');
    } on PlatformException {
      // 只影响启动时的底色，失败不必打扰。
    }
  }

  Future<bool> powerSaving() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('powerSaving') ?? false;
    } on PlatformException {
      return false;
    }
  }
}
