// 灵感模块内共用的小型 UI 片段。
import 'package:flutter/material.dart';

import '../../../core/db/database.dart';
import '../../../shared/record_tile.dart';

/// 未配置模型时的统一说明。
const aiNotReadyHint = '想用 AI 整理，先到「设置 → 模型厂商」填写 API Key 并启用一个模型。';

/// 状态徽章（docs/02 B1/B2）。未整理的原始记录是常态，返回 null 不占位。
Widget? fragmentStatusBadge(
  BuildContext context,
  Fragment fragment, {
  required bool optimizing,
}) {
  final scheme = Theme.of(context).colorScheme;
  if (optimizing) return StatusBadge(label: '整理中', color: scheme.tertiary);
  return switch (fragment.status) {
    FragmentStatus.raw => null,
    FragmentStatus.optimized => StatusBadge(
      label: '已整理',
      color: scheme.primary,
    ),
    FragmentStatus.failed => StatusBadge(label: '整理失败', color: scheme.error),
  };
}
