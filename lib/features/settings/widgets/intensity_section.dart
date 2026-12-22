import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_setting_keys.dart';
import '../../../core/db/database.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/intensity_picker.dart';
import '../../../shared/theme.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

Map<String, Object?> _decodeParams(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
  } on FormatException {
    // 参数损坏按空处理，重新保存即可修复。
  }
  return const {};
}

class IntensitySection extends ConsumerWidget {
  const IntensitySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets =
        ref.watch(intensityPresetsProvider).value ?? const <IntensityPreset>[];
    final current = ref.watch(defaultIntensityProvider).value ?? 'standard';
    return SettingsSection(
      title: '思考强度',
      subtitle: '所有 AI 功能默认用这一档，使用时也可以临时换。强度越高越细致，也越慢、越费额度。',
      children: [
        RadioGroup<String>(
          groupValue: current,
          onChanged: (value) {
            if (value == null) return;
            ref
                .read(settingsDbProvider)!
                .appSettingsDao
                .set(AppSettingKeys.defaultIntensity, value);
          },
          child: Column(
            children: [
              for (final preset in presets)
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: preset.code,
                  title: Text(preset.name),
                  subtitle: Text(_summary(preset.params)),
                  secondary: preset.code == 'custom'
                      ? TextButton(
                          onPressed: () => _editCustom(context, ref, preset),
                          child: const Text('修改参数'),
                        )
                      : null,
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _summary(String raw) {
    final params = _decodeParams(raw);
    final parts = [
      if (params['maxTokens'] != null) '最多输出 ${params['maxTokens']} token',
      if (params['temperature'] != null) '随机性 ${params['temperature']}',
      if (params['topP'] != null) '用词范围 ${params['topP']}',
    ];
    return parts.isEmpty ? '使用模型默认参数' : parts.join(' · ');
  }

  Future<void> _editCustom(
    BuildContext context,
    WidgetRef ref,
    IntensityPreset preset,
  ) async {
    final params = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => _CustomParamsDialog(params: _decodeParams(preset.params)),
    );
    if (params == null) return;
    await ref
        .read(settingsDbProvider)!
        .intensityPresetsDao
        .updateParams(preset.code, jsonEncode(params));
    if (context.mounted) showToast(context, '自定义参数已保存');
  }
}

class _CustomParamsDialog extends StatefulWidget {
  const _CustomParamsDialog({required this.params});

  final Map<String, Object?> params;

  @override
  State<_CustomParamsDialog> createState() => _CustomParamsDialogState();
}

class _CustomParamsDialogState extends State<_CustomParamsDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final key in const ['maxTokens', 'temperature', 'topP'])
      key: TextEditingController(text: '${widget.params[key] ?? ''}'),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    // 其余参数原样保留；留空表示交给模型决定。
    final params = {...widget.params};
    for (final MapEntry(:key, value: controller) in _controllers.entries) {
      final text = controller.text.trim();
      if (text.isEmpty) {
        params.remove(key);
      } else {
        params[key] = key == 'maxTokens' ? int.parse(text) : double.parse(text);
      }
    }
    Navigator.of(context).pop(params);
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      String key,
      String label,
      String helper,
      bool Function(num value) valid,
    ) => TextFormField(
      controller: _controllers[key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, helperText: helper),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return null;
        final number = key == 'maxTokens'
            ? int.tryParse(text)
            : double.tryParse(text);
        return number == null || !valid(number) ? '请按提示范围填写' : null;
      },
    );
    return AlertDialog(
      scrollable: true,
      title: const Text('自定义强度'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppTheme.panelGap,
            children: [
              field('maxTokens', '最多输出', '大于 0 的整数，单位 token', (v) => v > 0),
              field(
                'temperature',
                '随机性',
                '0 到 2，越大越发散；可不填',
                (v) => v >= 0 && v <= 2,
              ),
              field('topP', '用词范围', '0 到 1，越小越保守；可不填', (v) => v > 0 && v <= 1),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('保存')),
      ],
    );
  }
}
