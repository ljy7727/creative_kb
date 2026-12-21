// 设置页（docs/02 模块E）：各分组实现在 widgets/。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/breakpoints.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_header.dart';
import '../providers/settings_providers.dart';
import '../widgets/appearance_section.dart';
import '../widgets/data_section.dart';
import '../widgets/embedding_section.dart';
import '../widgets/intensity_section.dart';
import '../widgets/model_prices_section.dart';
import '../widgets/providers_section.dart';
import '../widgets/quota_section.dart';
import '../widgets/schema_section.dart';
import '../widgets/update_section.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  static const _sections = <(String, IconData, Widget)>[
    ('外观', Icons.palette_outlined, AppearanceSection()),
    ('厂商与 API Key', Icons.vpn_key_outlined, ProvidersSection()),
    ('向量化模型', Icons.hub_outlined, EmbeddingSection()),
    ('思考强度', Icons.psychology_outlined, IntensitySection()),
    ('额度防护', Icons.speed_outlined, QuotaSection()),
    ('模型单价', Icons.payments_outlined, ModelPricesSection()),
    ('Schema 注册表', Icons.account_tree_outlined, SchemaSection()),
    ('更新检查', Icons.system_update_outlined, UpdateSection()),
    ('数据导出 / 导入', Icons.backup_outlined, DataSection()),
  ];
  final _keys = List.generate(_sections.length, (_) => GlobalKey());
  final _scrollController = ScrollController();
  int _selected = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollTo(int index) {
    final target = _keys[index].currentContext;
    if (target == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _selected = index);
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(settingsDbProvider);
    if (db == null) {
      return const Scaffold(
        body: Center(child: Text('数据库未初始化，请从应用主入口启动后再配置。')),
      );
    }
    const header = WorkspaceHeader(
      title: '设置',
      subtitle: '连接 AI，管理创作方式，也照顾好你的本地数据。',
      icon: Icons.tune_rounded,
    );
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              AppBreakpoints.shellWidth(context, constraints.maxWidth) >=
              AppBreakpoints.workspaceMin;
          // 九个分组全部挂载，首次点击末尾索引也能取得目标位置。
          final content = SingleChildScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) header,
                Padding(
                  padding: AppTheme.listPadding.copyWith(
                    bottom:
                        AppTheme.gutter +
                        MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppTheme.sectionGap,
                    children: [
                      for (var i = 0; i < _sections.length; i++)
                        KeyedSubtree(key: _keys[i], child: _sections[i].$3),
                    ],
                  ),
                ),
              ],
            ),
          );
          if (!wide) return content;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppBreakpoints.maxContent,
              ),
              child: Column(
                children: [
                  header,
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 220,
                          child: ListView(
                            primary: false,
                            padding: AppTheme.listPadding,
                            children: [
                              for (var i = 0; i < _sections.length; i++)
                                ListTile(
                                  dense: true,
                                  selected: _selected == i,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: AppTheme.controlCorners,
                                  ),
                                  leading: Icon(_sections[i].$2, size: 20),
                                  title: Text(
                                    _sections[i].$1,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge,
                                  ),
                                  onTap: () => _scrollTo(i),
                                ),
                            ],
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: content),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
