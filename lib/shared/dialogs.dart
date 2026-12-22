import 'package:flutter/material.dart';

import 'workspace_frame.dart';

/// 底部轻提示：新提示立刻顶掉旧的。
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// 不可恢复操作的二次确认，确认按钮用危险色。
Future<bool> confirmDanger(
  BuildContext context, {
  required String title,
  required String message,
  String action = '删除',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        scrollable: true,
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(message),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(action),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}

/// 单个输入框的对话框，取消返回 null。
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
  String? label,
  String? hint,
  String action = '保存',
  bool multiline = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextPromptDialog(
    title: title,
    initial: initial,
    label: label,
    hint: hint,
    action: action,
    multiline: multiline,
  ),
);

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initial,
    required this.label,
    required this.hint,
    required this.action,
    required this.multiline,
  });

  final String title;
  final String initial;
  final String? label;
  final String? hint;
  final String action;
  final bool multiline;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text.trim());

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    isDirty: () => widget.multiline && _controller.text != widget.initial,
    label: '内容',
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: widget.multiline ? 640 : 480,
        child: TextField(
          controller: _controller,
          autofocus: true,
          minLines: widget.multiline ? 10 : 1,
          maxLines: widget.multiline ? 18 : 1,
          keyboardType: widget.multiline ? TextInputType.multiline : null,
          onSubmitted: widget.multiline ? null : (_) => _submit(),
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    ),
  );
}

/// 返回手势、返回键和点遮罩离开时，若有未保存内容先询问。
/// 保存成功后直接 `Navigator.pop`，不受拦截；取消按钮用 `maybePop`。
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({
    super.key,
    required this.isDirty,
    required this.label,
    required this.child,
  });

  final bool Function() isDirty;

  /// 出现在「当前…的修改将丢失」里的名称。
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      if (isDirty() && !await confirmDiscardChanges(context, label)) return;
      if (navigator.mounted) navigator.pop(result);
    },
    child: child,
  );
}
