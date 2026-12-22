// 最近明细表（docs/02 A5：最近 50 条，费用列无价显示 "—"）。
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/db/database.dart';
import '../../../shared/record_tile.dart';
import '../../../shared/theme.dart';

final _intFormat = NumberFormat('#,##0');
final _timeFormat = DateFormat('MM-dd HH:mm');

const _moduleLabels = <String, String>{
  'fragments': '灵感',
  'prompts': '提示词',
  'kb': '资料库',
  'usage': '用量',
  'settings': '设置',
};

const _taskLabels = <String, String>{
  'fragment_optimize': '整理灵感',
  'ocr': '识别图片文字',
  'kb_ingest': '整理入库',
  'kb_embed': '语义索引',
  'kb_research': '资料搜集',
  'generate': '生成提示词',
  'optimize': '改写提示词',
  'extract_variables': '提取变量',
};

/// taskType 英文标识 → 中文展示；未登记的原样显示。
String taskLabel(String taskType) => _taskLabels[taskType] ?? taskType;

/// module 英文标识 → 中文展示；未登记的原样显示。
String moduleLabel(String module) => _moduleLabels[module] ?? module;

class UsageDetailTable extends StatefulWidget {
  const UsageDetailTable({super.key, required this.entries});

  final List<UsageLogEntry> entries;

  @override
  State<UsageDetailTable> createState() => _UsageDetailTableState();
}

class _UsageDetailTableState extends State<UsageDetailTable> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppTheme.sectionGap),
        child: Center(child: Text('暂无明细')),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: Scrollbar(
            controller: _controller,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: AppTheme.controlGap),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: width < 740 ? 740 : width,
                ),
                child: DataTable(
                  columnSpacing: AppTheme.inset,
                  headingRowHeight: 36,
                  dataRowMinHeight: 40,
                  dataRowMaxHeight: 40,
                  headingTextStyle: Theme.of(context).textTheme.labelSmall,
                  dataTextStyle: Theme.of(context).textTheme.bodyMedium,
                  columns: const <DataColumn>[
                    DataColumn(label: Text('时间')),
                    DataColumn(label: Text('功能')),
                    DataColumn(label: Text('任务')),
                    DataColumn(label: Text('模型')),
                    DataColumn(label: Text('输入'), numeric: true),
                    DataColumn(label: Text('输出'), numeric: true),
                    DataColumn(label: Text('费用（元）'), numeric: true),
                    DataColumn(label: Text('状态')),
                  ],
                  rows: <DataRow>[
                    for (final entry in entries)
                      DataRow(
                        cells: <DataCell>[
                          DataCell(Text(_timeFormat.format(entry.ts))),
                          DataCell(Text(moduleLabel(entry.module))),
                          DataCell(Text(taskLabel(entry.taskType))),
                          DataCell(
                            Text(entry.model.isEmpty ? '—' : entry.model),
                          ),
                          DataCell(Text(_intFormat.format(entry.inputTokens))),
                          DataCell(Text(_intFormat.format(entry.outputTokens))),
                          // 查不到价格表只记 token，费用显示 "—"（docs/00 D5）。
                          DataCell(
                            Text(
                              entry.costEstimate == null
                                  ? '—'
                                  : entry.costEstimate!.toStringAsFixed(4),
                            ),
                          ),
                          DataCell(_statusCell(entry)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _statusCell(UsageLogEntry entry) {
    final (color, label) = switch (entry.status) {
      UsageStatus.ok => (AppTheme.success(context), '成功'),
      UsageStatus.error => (Theme.of(context).colorScheme.error, '失败'),
      UsageStatus.blocked => (AppTheme.warning(context), '已拦截'),
    };
    final chip = StatusBadge(label: label, color: color);
    final error = entry.error;
    if (error == null || error.isEmpty) return chip;
    return Tooltip(message: error, child: chip);
  }
}
