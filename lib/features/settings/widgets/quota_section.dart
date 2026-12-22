import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_setting_keys.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/theme.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

class QuotaSection extends ConsumerStatefulWidget {
  const QuotaSection({super.key});

  @override
  ConsumerState<QuotaSection> createState() => _QuotaSectionState();
}

class _QuotaSectionState extends ConsumerState<QuotaSection> {
  final _single = TextEditingController();
  final _daily = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _single.dispose();
    _daily.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final values = await ref.read(settingsDbProvider)?.appSettingsDao.getAll();
    if (values == null || !mounted) return;
    _single.text = values[AppSettingKeys.singleTaskMaxTokens] ?? '';
    _daily.text = values[AppSettingKeys.dailyMaxTokens] ?? '';
  }

  Future<void> _save() async {
    final single = int.tryParse(_single.text.trim());
    final daily = int.tryParse(_daily.text.trim());
    if (single == null || single <= 0 || daily == null || daily <= 0) {
      showToast(context, '两项都要填大于 0 的整数');
      return;
    }
    final settings = ref.read(settingsDbProvider)!.appSettingsDao;
    await settings.set(AppSettingKeys.singleTaskMaxTokens, '$single');
    await settings.set(AppSettingKeys.dailyMaxTokens, '$daily');
    if (mounted) showToast(context, '额度上限已保存');
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController controller, String label) => SizedBox(
      width: 240,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, suffixText: 'token'),
      ),
    );
    return SettingsSection(
      title: '额度上限',
      subtitle: '防止意外花费。当天用量达到每日上限后，新的 AI 任务会被拦下，第二天恢复。',
      children: [
        Wrap(
          spacing: AppTheme.panelGap,
          runSpacing: AppTheme.panelGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            field(_single, '单次任务最多输出'),
            field(_daily, '每日最多使用'),
            FilledButton(onPressed: _save, child: const Text('保存')),
          ],
        ),
      ],
    );
  }
}
