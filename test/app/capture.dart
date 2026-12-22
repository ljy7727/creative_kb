// 布局测试共用的截图工具：仅在 --dart-define=CREATIVE_KB_CAPTURE=true 时生效，
// 图片写到 build/test_screenshots/。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const captureEnabled = bool.fromEnvironment('CREATIVE_KB_CAPTURE');

/// 加载真实中文字体与图标；测试默认字体只会画方块。
Future<void> loadCaptureFonts(WidgetTester tester) async {
  if (!captureEnabled) return;
  final root = Platform.environment['FLUTTER_ROOT'];
  await tester.runAsync(() async {
    for (final (family, path) in [
      ('Microsoft YaHei', 'C:/Windows/Fonts/msyh.ttc'),
      (
        'MaterialIcons',
        '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      ),
    ]) {
      final file = File(path);
      if (!await file.exists()) continue;
      final bytes = ByteData.sublistView(await file.readAsBytes());
      await (FontLoader(family)..addFont(Future.value(bytes))).load();
    }
  });
}

/// 截取 [boundaryKey] 对应的 RepaintBoundary。
Future<void> capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String name,
) async {
  if (!captureEnabled) return;
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final output = File('build/test_screenshots/$name.png');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(bytes!.buffer.asUint8List());
  });
}
