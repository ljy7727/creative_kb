import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'app_palette.dart';

/// 图片的整体明暗，以及要盖多浓的底色文字才看得清。
class PictureTone {
  const PictureTone({required this.dark, required this.veil});

  final bool dark;
  final double veil;

  /// 解码图片并取样；不是图片或已损坏时抛异常。
  static Future<PictureTone> read(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 32,
      targetHeight: 48,
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    try {
      final data = (await image.toByteData())!;
      return of([
        for (var i = 0; i < data.lengthInBytes; i += 4)
          Color.fromARGB(
            255,
            data.getUint8(i),
            data.getUint8(i + 1),
            data.getUint8(i + 2),
          ),
      ]);
    } finally {
      image.dispose();
    }
  }

  static PictureTone of(List<Color> pixels) {
    final light = pixels.fold(0.0, (sum, c) => sum + c.computeLuminance());
    final dark = light / pixels.length < 0.3;
    final palette = dark ? AppPalette.photoDark : AppPalette.photoLight;
    final texts = [palette.text, palette.muted, palette.accent];
    var veil = 0.24;
    // 允许最差的 4% 不达标，免得几个亮点把整张图盖没。
    while (veil < 0.9) {
      final cover = palette.page.withValues(alpha: veil);
      final unreadable = pixels.where((pixel) {
        final shown = Color.alphaBlend(cover, pixel);
        return texts.any((text) => contrastRatio(text, shown) < 4.5);
      });
      if (unreadable.length <= pixels.length * 0.04) break;
      veil += 0.02;
    }
    return PictureTone(dark: dark, veil: veil);
  }
}

/// WCAG 对比度。
double contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}
