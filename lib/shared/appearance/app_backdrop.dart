import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'photo_library.dart';
import 'scene_view.dart';

/// 整个应用的背景，铺在所有页面下面。优先级：启用的图片 > 动态画面 > 纯色。
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({
    super.key,
    required this.palette,
    required this.photo,
    required this.moving,
    required this.child,
  });

  final AppPalette palette;
  final BackgroundPhoto? photo;
  final bool moving;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    final media = MediaQuery.of(context);
    return ColoredBox(
      color: palette.page,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photo != null)
            Image.file(
              photo.file,
              key: ValueKey(photo.name),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              // 按屏幕大小解码，几千万像素的照片也不会占满内存。
              cacheWidth: math.min(
                2560,
                (math.max(media.size.width, media.size.height * 0.75) *
                        media.devicePixelRatio)
                    .round(),
              ),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            )
          else if (palette.scene)
            RepaintBoundary(
              child: SceneView(
                key: ValueKey(palette.id),
                id: palette.id,
                moving: moving && !media.disableAnimations,
              ),
            ),
          if (photo != null || palette.scene)
            ColoredBox(
              color: palette.page.withValues(
                alpha: photo?.veil ?? palette.veil,
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// 页面底色透明时，两页叠着切换会重影：旧页先淡出，新页再淡入。
class FadeThroughTransitions extends PageTransitionsBuilder {
  const FadeThroughTransitions();

  static final _enter = CurveTween(curve: const Interval(0.35, 1));
  static final _leave = Tween<double>(
    begin: 1,
    end: 0,
  ).chain(CurveTween(curve: const Interval(0, 0.35)));
  static final _slide = Tween<Offset>(
    begin: const Offset(0.04, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: secondaryAnimation.drive(_leave),
    child: FadeTransition(
      opacity: animation.drive(_enter),
      child: SlideTransition(position: animation.drive(_slide), child: child),
    ),
  );
}
