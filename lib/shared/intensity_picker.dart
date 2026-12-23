// 思考强度（docs/02 A4）的共用数据源与选择器：所有 AI 发起处都用这里的实现。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../core/db/app_setting_keys.dart';
import '../core/db/database.dart';
import '../core/db/database_provider.dart';
import '../core/llm/intensity.dart';

/// 强度预设列表；数据库未注入（纯 UI 冒烟）时保持加载态。
final intensityPresetsProvider = StreamProvider<List<IntensityPreset>>((ref) {
  try {
    return ref
        .watch(appDatabaseProvider)
        .intensityPresetsDao
        .watchAll()
        .map(
          (presets) => [...presets]
            ..sort(
              (a, b) => IntensityCodes.all
                  .indexOf(a.code)
                  .compareTo(IntensityCodes.all.indexOf(b.code)),
            ),
        );
  } on ProviderException {
    return const Stream.empty();
  }
});

/// 全局默认强度 code（设置项，缺省 standard）。
final defaultIntensityProvider = StreamProvider<String>((ref) {
  try {
    return ref
        .watch(appDatabaseProvider)
        .appSettingsDao
        .watch(AppSettingKeys.defaultIntensity)
        .map(
          (value) =>
              value == null || value.isEmpty ? IntensityCodes.standard : value,
        );
  } on ProviderException {
    return Stream.value(IntensityCodes.standard);
  }
});

/// 界面当前选中的档位：用户没选过时跟随全局默认，失效的档位回落 standard。
String resolveIntensityCode(
  String? chosen,
  String? defaultCode,
  List<IntensityPreset> presets,
) {
  for (final code in [chosen, defaultCode]) {
    if (code != null &&
        (presets.isEmpty || presets.any((preset) => preset.code == code))) {
      return code;
    }
  }
  return IntensityCodes.standard;
}

extension IntensityRef on WidgetRef {
  String readIntensityCode(String? chosen) => resolveIntensityCode(
    chosen,
    read(defaultIntensityProvider).value,
    read(intensityPresetsProvider).value ?? const [],
  );

  IntensityParams readIntensityParams(String? chosen) {
    final code = readIntensityCode(chosen);
    for (final preset
        in read(intensityPresetsProvider).value ?? const <IntensityPreset>[]) {
      if (preset.code == code) return IntensityParams.fromPreset(preset);
    }
    return IntensityParams(code: code);
  }
}

/// 档位的中文名；未知 code 原样返回。
String intensityLabel(String code, List<IntensityPreset> presets) {
  for (final preset in presets) {
    if (preset.code == code) return preset.name;
  }
  return switch (code) {
    IntensityCodes.fast => '不思考',
    IntensityCodes.standard => '低',
    IntensityCodes.deep => '高',
    IntensityCodes.max => '最高',
    IntensityCodes.custom => '自定义',
    _ => code,
  };
}

/// 思考强度下拉框。[value] 为 null 表示跟随全局默认。
class IntensityDropdown extends ConsumerWidget {
  const IntensityDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.width = 168,
  });

  final String? value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  /// null = 占满可用宽度。
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets = ref.watch(intensityPresetsProvider).value ?? const [];
    final code = resolveIntensityCode(
      value,
      ref.watch(defaultIntensityProvider).value,
      presets,
    );
    final known = presets.any((preset) => preset.code == code);
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<String>(
        // 预设与默认档位异步到达：值变化时重建，否则 initialValue 不更新。
        key: ValueKey('intensity-$known-$code'),
        isExpanded: true,
        initialValue: known ? code : null,
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: const InputDecoration(labelText: '思考强度'),
        items: [
          for (final preset in presets)
            DropdownMenuItem(value: preset.code, child: Text(preset.name)),
        ],
        onChanged: enabled && presets.isNotEmpty
            ? (code) {
                if (code != null) onChanged(code);
              }
            : null,
      ),
    );
  }
}
