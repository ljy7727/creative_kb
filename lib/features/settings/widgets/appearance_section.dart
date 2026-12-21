import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_setting_keys.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    return SettingsSection(
      title: '外观',
      subtitle: '主题即时生效；按 Ctrl+K 可在任意页面全局搜索。',
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<ThemeMode>(
            key: const ValueKey('theme-mode-selector'),
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_outlined),
                label: Text('跟随系统'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined),
                label: Text('浅色'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined),
                label: Text('深色'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) async {
              final db = ref.read(settingsDbProvider);
              if (db == null) return;
              await db.appSettingsDao.set(
                AppSettingKeys.themeMode,
                selection.first.name,
              );
            },
          ),
        ),
      ],
    );
  }
}
