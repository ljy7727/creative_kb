import 'package:flutter/widgets.dart';

/// 壳宽决定导航和分类栏，列表详情还须满足模块自身的可用宽度。
class AppBreakpoints extends InheritedWidget {
  const AppBreakpoints({super.key, required this.width, required super.child});

  static const railMin = 700.0;
  static const labeledMin = 900.0;
  static const workspaceMin = 1100.0;
  static const maxContent = 1400.0;
  final double width;

  static double shellWidth(BuildContext context, double available) =>
      context.dependOnInheritedWidgetOfExactType<AppBreakpoints>()?.width ??
      available;

  static bool hasMasterDetail(BuildContext context, double available) =>
      shellWidth(context, available) >= workspaceMin && available >= 850;

  static bool hasSidePanel(BuildContext context, double available) =>
      shellWidth(context, available) >= labeledMin && available >= 760;

  /// 一级页面两侧留白：标题与下方内容共用，保证左右对齐。
  static double gutter(BuildContext context, double available) =>
      shellWidth(context, available) >= labeledMin ? 24 : 16;

  @override
  bool updateShouldNotify(AppBreakpoints oldWidget) => oldWidget.width != width;
}
