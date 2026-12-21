// 密码本详情（v0.3）：字段点击复制（双击），支持自定义字段与备注。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../providers/passwords_providers.dart';
import '../services/password_service.dart';
import 'password_edit_page.dart';

class PasswordDetailPage extends StatelessWidget {
  const PasswordDetailPage({super.key, required this.entryId});

  final int entryId;

  @override
  Widget build(BuildContext context) => PasswordDetailView(entryId: entryId);
}

class PasswordDetailView extends ConsumerStatefulWidget {
  const PasswordDetailView({super.key, required this.entryId, this.onClose});

  final int entryId;
  final VoidCallback? onClose;

  @override
  ConsumerState<PasswordDetailView> createState() => _PasswordDetailViewState();
}

class _PasswordDetailViewState extends ConsumerState<PasswordDetailView> {
  PasswordEntryView? _entry;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entry = await ref
          .read(passwordServiceProvider)
          .load(widget.entryId);
      if (!mounted) return;
      setState(() {
        _entry = entry;
        _loading = false;
        _error = entry == null ? '条目不存在或已被删除' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '读取失败：$e';
      });
    }
  }

  Future<void> _copy(String label, String value) async {
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    scheduleClipboardClear(value);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${label.isEmpty ? '已复制' : '已复制「$label」'}，'
            '${clipboardClearDelay.inSeconds} 秒后自动清除',
          ),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  Future<void> _delete() async {
    final entry = _entry;
    if (entry == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除条目？'),
        content: const Text('删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(passwordServiceProvider).delete(entry.id);
    if (!mounted) return;
    if (widget.onClose != null) {
      widget.onClose?.call();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PasswordEditPage(entryId: widget.entryId),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = _entry;
    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(child: Text(_error!))
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: AppTheme.pagePadding,
                children: [
                  if (entry!.fields.isEmpty)
                    const Card(
                      child: ListTile(
                        title: Text('暂无字段'),
                        subtitle: Text('点右上角编辑，添加账号、密码等自定义项。'),
                      ),
                    )
                  else
                    for (final field in entry.fields)
                      Card(
                        margin: const EdgeInsets.only(
                          bottom: AppTheme.controlGap,
                        ),
                        child: ListTile(
                          title: Text(
                            field.label.isEmpty ? '（未命名）' : field.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          subtitle: GestureDetector(
                            // 双击复制该字段的值（需求：双击 123 即复制）。
                            onDoubleTap: () => _copy(field.label, field.value),
                            child: Tooltip(
                              message: '双击复制',
                              waitDuration: const Duration(milliseconds: 400),
                              child: SelectableText(
                                field.value,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: '复制',
                            onPressed: () => _copy(field.label, field.value),
                            icon: const Icon(Icons.copy_outlined),
                          ),
                        ),
                      ),
                  if (entry.note.isNotEmpty) ...[
                    const SizedBox(height: AppTheme.controlGap),
                    Card(
                      child: Padding(
                        padding: AppTheme.compactPagePadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '备注',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppTheme.smallGap),
                            SelectableText(entry.note),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
    return WorkspaceDetail(
      title: entry?.name ?? '密码本',
      onClose: widget.onClose,
      actions: [
        if (entry != null) ...[
          IconButton(
            tooltip: '编辑',
            onPressed: _edit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: '删除',
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ],
      body: body,
    );
  }
}

/// 复制敏感内容后自动清除剪贴板的延迟。
const clipboardClearDelay = Duration(seconds: 60);

Timer? _clipboardTimer;

/// [clipboardClearDelay] 后若剪贴板仍是 [value] 则清空（用户已复制别的内容时不动）。
/// 页面关闭后计时器继续有效。
void scheduleClipboardClear(String value) {
  _clipboardTimer?.cancel();
  _clipboardTimer = Timer(clipboardClearDelay, () async {
    try {
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current?.text == value) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } catch (_) {
      // 剪贴板不可用（无焦点等）：忽略。
    }
  });
}
