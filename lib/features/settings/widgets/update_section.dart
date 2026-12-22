import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_setting_keys.dart';
import '../../../core/update/update_checker.dart';
import '../../../core/update/update_dialog.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/formats.dart';
import '../../../shared/theme.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

class UpdateSection extends ConsumerStatefulWidget {
  const UpdateSection({super.key});

  @override
  ConsumerState<UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends ConsumerState<UpdateSection> {
  bool _checking = false;
  String? _lastChecked;

  Future<void> _checkNow() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final result = await ref
          .read(updateCheckerProvider)
          .checkDefault(currentVersion: await resolveCurrentVersion());
      if (!mounted) return;
      if (result.hasUpdate) {
        await showUpdateDialog(context, result);
      } else {
        showToast(context, '当前已是最新版本（${result.currentVersion}）');
      }
      _lastChecked = '上次检查：${friendlyTime(DateTime.now())}';
    } catch (e) {
      if (mounted) showToast(context, '检查更新失败：$e');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final autoCheck = ref.watch(updateAutoCheckProvider).value ?? true;
    final version = ref.watch(appVersionProvider).value;
    return SettingsSection(
      title: '软件更新',
      subtitle: version == null ? null : '当前版本 $version',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('启动时自动检查'),
          value: autoCheck,
          onChanged: (value) async {
            await ref
                .read(settingsDbProvider)!
                .appSettingsDao
                .set(AppSettingKeys.updateAutoCheck, value ? 'true' : 'false');
          },
        ),
        const SizedBox(height: AppTheme.controlGap),
        Wrap(
          spacing: AppTheme.panelGap,
          runSpacing: AppTheme.controlGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _checking ? null : _checkNow,
              icon: _checking
                  ? const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.system_update_alt),
              label: Text(_checking ? '正在检查…' : '检查更新'),
            ),
            if (_lastChecked != null)
              Text(_lastChecked!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}
