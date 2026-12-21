import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_setting_keys.dart';
import '../../../core/db/database.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

class IntensitySection extends ConsumerWidget {
  const IntensitySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets =
        ref.watch(intensityPresetsSettingsProvider).value ??
        const <IntensityPreset>[];
    final current = ref.watch(defaultIntensityProvider).value ?? 'standard';
    return SettingsSection(
      title: '思考强度',
      subtitle: '所有 AI 功能的默认强度；各功能发起处仍可临时切换。',
      children: [
        RadioGroup<String>(
          groupValue: current,
          onChanged: (value) async {
            if (value == null) return;
            await ref
                .read(settingsDbProvider)!
                .appSettingsDao
                .set(AppSettingKeys.defaultIntensity, value);
          },
          child: Column(
            children: [
              for (final preset in presets)
                RadioListTile<String>(
                  dense: true,
                  value: preset.code,
                  title: Text(preset.name),
                  subtitle: Text(_paramsSummary(preset.params)),
                ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: presets.isEmpty
                ? null
                : () => _showCustomParamsDialog(context, ref, presets),
            icon: const Icon(Icons.tune),
            label: const Text('编辑「自定义」参数'),
          ),
        ),
      ],
    );
  }

  String _paramsSummary(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final parts = <String>[
          if (decoded['temperature'] != null)
            'temperature=${decoded['temperature']}',
          if (decoded['maxTokens'] != null) 'maxTokens=${decoded['maxTokens']}',
          if (decoded['topP'] != null) 'topP=${decoded['topP']}',
        ];
        return parts.join('，');
      }
    } catch (_) {}
    return raw;
  }

  Future<void> _showCustomParamsDialog(
    BuildContext context,
    WidgetRef ref,
    List<IntensityPreset> presets,
  ) async {
    final custom = presets.where((p) => p.code == 'custom').firstOrNull;
    if (custom == null) {
      showSettingsToast(context, '没有「自定义」预设');
      return;
    }
    double? temperature;
    int? maxTokens;
    double? topP;
    try {
      final decoded = jsonDecode(custom.params);
      if (decoded is Map<String, dynamic>) {
        temperature = (decoded['temperature'] as num?)?.toDouble();
        maxTokens = (decoded['maxTokens'] as num?)?.toInt();
        topP = (decoded['topP'] as num?)?.toDouble();
      }
    } catch (_) {}
    final temperatureCtrl = TextEditingController(
      text: temperature?.toString() ?? '',
    );
    final topPCtrl = TextEditingController(text: topP?.toString() ?? '');
    final maxTokensCtrl = TextEditingController(
      text: maxTokens?.toString() ?? '',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('自定义强度参数'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: temperatureCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'temperature（0–2）'),
            ),
            TextField(
              controller: topPCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'topP（0–1，可空）'),
            ),
            TextField(
              controller: maxTokensCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'maxTokens'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final params = jsonEncode({
      if (temperatureCtrl.text.trim().isNotEmpty)
        'temperature': double.tryParse(temperatureCtrl.text.trim()),
      if (topPCtrl.text.trim().isNotEmpty)
        'topP': double.tryParse(topPCtrl.text.trim()),
      if (maxTokensCtrl.text.trim().isNotEmpty)
        'maxTokens': int.tryParse(maxTokensCtrl.text.trim()),
    });
    await ref
        .read(settingsDbProvider)!
        .intensityPresetsDao
        .updateParams('custom', params);
    if (context.mounted) showSettingsToast(context, '自定义参数已保存');
  }
}
