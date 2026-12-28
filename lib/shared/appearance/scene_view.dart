import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 自动化测试没有显卡，逐像素硬算一帧要好几秒，默认只显示静态图。
@visibleForTesting
bool sceneShadersEnabled = !Platform.environment.containsKey('FLUTTER_TEST');

/// 静态图所在的画面坐标：宽为 1，y 朝上，从 1.4 到 -1.5（与着色器一致）。
const _stillTop = 1.4;
const _stillHeight = 2.9;
const _stillTime = 12.0;

/// 动态画面。先放静态图，着色器就绪后接着同一时刻往下演；
/// 应用不在前台、关闭动画或省电时停在当前画面。
class SceneView extends StatefulWidget {
  const SceneView({super.key, required this.id, required this.moving});

  final String id;
  final bool moving;

  @override
  State<SceneView> createState() => _SceneViewState();
}

class _SceneViewState extends State<SceneView> {
  static const _interval = Duration(milliseconds: 45);

  /// 离屏画面的像素上限；画面本身柔和，放大后看不出差别，但省电得多。
  /// 显卡跟不上时逐级降低。
  static const _pixelLevels = [600000.0, 360000.0, 220000.0, 130000.0];

  /// 连续这么多帧的绘制耗时中位数超过上限，就降一级。
  static const _sampleCount = 24;
  static const _slowRaster = Duration(milliseconds: 20);

  final _frame = ValueNotifier<ui.Image?>(null);
  late final AppLifecycleListener _lifecycle;
  ui.FragmentShader? _shader;
  Timer? _timer;
  double _time = _stillTime;
  Size _size = Size.zero;
  bool _foreground = true;
  int _level = 0;
  final _rasters = <Duration>[];

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = state == AppLifecycleState.resumed;
        _updateTimer();
      },
    );
    _load();
  }

  @override
  void didUpdateWidget(SceneView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moving != widget.moving) _updateTimer();
  }

  @override
  void dispose() {
    _stop();
    _lifecycle.dispose();
    _frame.value?.dispose();
    _frame.dispose();
    _shader?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!sceneShadersEnabled) return;
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/${widget.id}.frag',
      );
      if (!mounted) return;
      _shader = program.fragmentShader();
      _draw();
      _updateTimer();
    } catch (error) {
      // 显卡不支持时一直显示静态图。
      debugPrint('动态画面 ${widget.id} 无法播放：$error');
    }
  }

  void _updateTimer() {
    final run = widget.moving && _foreground && _shader != null;
    if (run == (_timer != null)) return;
    if (!run) return _stop();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _timer = Timer.periodic(_interval, (_) {
      _time += _interval.inMilliseconds / 1000;
      _draw();
    });
  }

  void _stop() {
    if (_timer == null) return;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _rasters.clear();
    _timer?.cancel();
    _timer = null;
  }

  /// 只降不升：来回切换清晰度比画面稍软更显眼。
  void _onTimings(List<ui.FrameTiming> timings) {
    if (_level == _pixelLevels.length - 1) return;
    _rasters.addAll([for (final timing in timings) timing.rasterDuration]);
    if (_rasters.length < _sampleCount) return;
    _rasters.sort();
    if (_rasters[_rasters.length ~/ 2] > _slowRaster) _level++;
    _rasters.clear();
  }

  void _resize(Size size) {
    if (size == _size) return;
    _size = size;
    // 布局过程中不能通知重绘，放到这一帧之后。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _draw();
    });
  }

  void _draw() {
    final shader = _shader;
    if (shader == null || _size.isEmpty) return;
    final ratio = math.min(
      1.5,
      math.sqrt(_pixelLevels[_level] / (_size.width * _size.height)),
    );
    final width = math.max(1, (_size.width * ratio).round());
    final height = math.max(1, (_size.height * ratio).round());
    shader
      ..setFloat(0, width.toDouble())
      ..setFloat(1, height.toDouble())
      ..setFloat(2, _time);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Offset.zero & Size(width.toDouble(), height.toDouble()),
      Paint()..shader = shader,
    );
    final picture = recorder.endRecording();
    final previous = _frame.value;
    _frame.value = picture.toImageSync(width, height);
    picture.dispose();
    previous?.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      _resize(size);
      return ValueListenableBuilder<ui.Image?>(
        valueListenable: _frame,
        child: SceneStill(id: widget.id),
        builder: (context, image, still) => image == null
            ? still!
            : RawImage(
                image: image,
                width: size.width,
                height: size.height,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
              ),
      );
    },
  );
}

/// 画面的静态图，位置与动画完全对齐；[focus] 是显示在中间的画面高度。
class SceneStill extends StatelessWidget {
  const SceneStill({super.key, required this.id, this.focus = 0});

  final String id;
  final double focus;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final unit = math.max(size.width, size.height / 2.8);
      return ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: (size.width - unit) / 2,
              top: size.height / 2 - (_stillTop - focus) * unit,
              width: unit,
              height: _stillHeight * unit,
              child: Image.asset(
                'assets/scenes/$id.webp',
                fit: BoxFit.fill,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      );
    },
  );
}
