import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_setting_keys.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

class QuotaSection extends ConsumerStatefulWidget {
  const QuotaSection({super.key});

  @override
  ConsumerState<QuotaSection> createState() => _QuotaSectionState();
}

class _QuotaSectionState extends ConsumerState<QuotaSection> {
  final _singleController = TextEditingController();
  final _dailyController = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _singleController.dispose();
    _dailyController.dispose();
    super.dispose();
  }

  Future<void> _loadOnce() async {
    if (_loaded) return;
    _loaded = true;
    final db = ref.read(settingsDbProvider);
    if (db == null) return;
    final values = await db.appSettingsDao.getAll();
    _singleController.text = values[AppSettingKeys.singleTaskMaxTokens] ?? '';
    _dailyController.text = values[AppSettingKeys.dailyMaxTokens] ?? '';
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final single = int.tryParse(_singleController.text.trim());
    final daily = int.tryParse(_dailyController.text.trim());
    if (single == null || single <= 0 || daily == null || daily <= 0) {
      showSettingsToast(context, '请输入正整数额度');
      return;
    }
    final db = ref.read(settingsDbProvider)!;
    await db.appSettingsDao.set(AppSettingKeys.singleTaskMaxTokens, '$single');
    await db.appSettingsDao.set(AppSettingKeys.dailyMaxTokens, '$daily');
    if (mounted) {
      showSettingsToast(context, '额度已保存：单次 $single / 每日 $daily token');
    }
  }

  @override
  Widget build(BuildContext context) {
    _loadOnce();
    return SettingsSection(
      title: '额度防护',
      subtitle: '单次任务 max_tokens 封顶；当日累计超过日上限后新任务被拦截并在用量页留痕。',
      children: [
        TextField(
          controller: _singleController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: '单次任务 token 上限',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _dailyController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: '每日 token 上限',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonal(onPressed: _save, child: const Text('保存')),
        ),
      ],
    );
  }
}
