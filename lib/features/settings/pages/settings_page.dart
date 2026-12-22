// 设置页（docs/02 模块E）：各分组实现在 widgets/。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/breakpoints.dart';
import '../../../shared/record_tile.dart';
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
    ('模型厂商', Icons.vpn_key_outlined, ProvidersSection()),
    ('语义检索模型', Icons.hub_outlined, EmbeddingSection()),
    ('思考强度', Icons.psychology_outlined, IntensitySection()),
    ('额度上限', Icons.speed_outlined, QuotaSection()),
    ('模型单价', Icons.payments_outlined, ModelPricesSection()),
    ('资料模板', Icons.account_tree_outlined, SchemaSection()),
    ('软件更新', Icons.system_update_outlined, UpdateSection()),
    ('数据备份', Icons.backup_outlined, DataSection()),
  ];
  final _keys = List.generate(_sections.length, (_) => GlobalKey());
  final _scrollController = ScrollController();
  final _contentKey = GlobalKey();
  int _selected = 0;
  bool _jumping = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _scrollTo(int index) async {
    final target = _keys[index].currentContext;
    if (target == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _selected = index);
    _jumping = true;
    await Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
    _jumping = false;
  }

  /// 手动滚动时，左侧导航跟着高亮当前看到的分组。
  bool _syncSelection(ScrollUpdateNotification notification) {
    if (_jumping || notification.depth != 0) return false;
    final viewport = _contentKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox) return false;
    var current = 0;
    if (notification.metrics.extentAfter < 1) {
      current = _sections.length - 1;
    } else {
      for (var i = 0; i < _keys.length; i++) {
        final box = _keys[i].currentContext?.findRenderObject();
        if (box is! RenderBox) continue;
        if (box.localToGlobal(Offset.zero, ancestor: viewport).dy > 80) break;
        current = i;
      }
    }
    if (current != _selected) setState(() => _selected = current);
    return false;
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
      subtitle: '连接 AI 模型，调整使用习惯，备份数据。',
    );
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              AppBreakpoints.shellWidth(context, constraints.maxWidth) >=
              AppBreakpoints.workspaceMin;
          final gutter = AppBreakpoints.gutter(context, constraints.maxWidth);
          // 九个分组全部挂载，首次点击末尾索引也能取得目标位置。
          final content = SingleChildScrollView(
            key: _contentKey,
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) header,
                Padding(
                  padding: AppTheme.listPadding.copyWith(
                    left: wide ? null : gutter,
                    right: gutter,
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
                            padding: AppTheme.listPadding.copyWith(
                              // 导航项自带 10 像素内边距，抵掉后与标题对齐。
                              left: gutter - 10,
                            ),
                            children: [
                              for (var i = 0; i < _sections.length; i++)
                                SideNavTile(
                                  icon: _sections[i].$2,
                                  label: _sections[i].$1,
                                  selected: _selected == i,
                                  onTap: () => _scrollTo(i),
                                ),
                            ],
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: NotificationListener<ScrollUpdateNotification>(
                            onNotification: _syncSelection,
                            child: content,
                          ),
                        ),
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
