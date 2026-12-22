import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/dialogs.dart';
import '../providers/settings_providers.dart';
import '../services/backup_service.dart';
import 'settings_section.dart';

class DataSection extends ConsumerStatefulWidget {
  const DataSection({super.key});

  @override
  ConsumerState<DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends ConsumerState<DataSection> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final service = await ref.read(backupServiceProvider.future);
      if (service == null) {
        if (mounted) showToast(context, '数据目录不可用，无法导出');
        return;
      }
      // 有密码本主密钥时询问是否用口令一并导出（否则换设备后密码本无法解开）。
      String? passphrase;
      final box = service.secretBox;
      if (box != null && await box.hasMasterKey()) {
        if (!mounted) return;
        final choice = await showDialog<_ExportKeyChoice>(
          context: context,
          builder: (_) => const _ExportKeyDialog(),
        );
        if (choice == null) return;
        passphrase = choice.passphrase;
      }
      final file = await service.exportTo(
        service.exportsDir,
        keyPassphrase: passphrase,
      );
      if (mounted) {
        showToast(
          context,
          passphrase == null
              ? '已导出到 ${file.path}'
              : '已导出到 ${file.path}（含口令保护的密码本密钥）',
        );
      }
    } catch (e) {
      if (mounted) showToast(context, '导出失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final service = await ref.read(backupServiceProvider.future);
      if (service == null) {
        if (mounted) showToast(context, '数据目录不可用，无法导入');
        return;
      }
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      final path = picked?.path;
      if (path == null) return;
      final bytes = await File(path).readAsBytes();

      String? passphrase;
      var skipKey = false;
      File? backup;
      String? keyError;
      while (backup == null) {
        try {
          backup = await service.importFrom(
            bytes,
            keyPassphrase: passphrase,
            skipKey: skipKey,
          );
        } on BackupKeyPassphraseRequired {
          if (!mounted) return;
          final choice = await showDialog<_ImportKeyChoice>(
            context: context,
            builder: (_) => _ImportKeyDialog(error: keyError),
          );
          if (choice == null) return;
          passphrase = choice.passphrase;
          skipKey = choice.skip;
        } on BackupValidationException catch (e) {
          // 口令错误：重新询问；其他校验问题直接报告。
          if (passphrase != null && e.issues.contains('备份口令不正确')) {
            keyError = '口令不正确，请重试';
            passphrase = null;
            continue;
          }
          rethrow;
        }
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: const Text('导入完成，需要重启'),
            content: Text(
              '备份已校验通过，将在应用重新打开时换入'
              '${skipKey ? '（未导入密码本密钥）' : ''}。\n'
              '为避免新写入的内容被替换，请现在关闭应用后重新打开。\n\n'
              '导入前的数据已自动备份到：\n${backup!.path}',
            ),
            actions: [
              FilledButton(
                key: const ValueKey('import-restart'),
                onPressed: () async {
                  try {
                    await ref.read(settingsDbProvider)?.close();
                  } finally {
                    exit(0);
                  }
                },
                child: const Text('关闭应用'),
              ),
            ],
          ),
        ),
      );
    } on BackupValidationException catch (e) {
      if (mounted) showToast(context, e.toString());
    } catch (e) {
      if (mounted) showToast(context, '导入失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      title: '数据备份',
      subtitle: '把全部内容打包成一个文件。换电脑或重装后，从这个文件恢复。导入前会先自动备份现有数据。',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.archive_outlined),
              label: const Text('导出备份'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.unarchive_outlined),
              label: const Text('从备份导入'),
            ),
          ],
        ),
      ],
    );
  }
}

class _ExportKeyChoice {
  const _ExportKeyChoice(this.passphrase);
  final String? passphrase;
}

/// 导出时为密码本主密钥设置备份口令（可跳过）。
class _ExportKeyDialog extends StatefulWidget {
  const _ExportKeyDialog();

  @override
  State<_ExportKeyDialog> createState() => _ExportKeyDialogState();
}

class _ExportKeyDialogState extends State<_ExportKeyDialog> {
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (_pass.text.length < 6) {
      setState(() => _error = '口令至少 6 位');
      return;
    }
    if (_pass.text != _confirm.text) {
      setState(() => _error = '两次输入不一致');
      return;
    }
    Navigator.of(context).pop(_ExportKeyChoice(_pass.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('保护密码本密钥'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '密码本的加密密钥保存在本机系统安全存储中。设置备份口令后，'
                '密钥会被口令加密后放进备份，在其他设备或重装后导入时输入口令即可解开密码本。'
                '\n不设置则备份只能在本机恢复密码本。口令无法找回，请妥善保管。',
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('export-key-pass'),
                controller: _pass,
                obscureText: true,
                decoration: const InputDecoration(labelText: '备份口令'),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('export-key-confirm'),
                controller: _confirm,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: '再次输入',
                  errorText: _error,
                ),
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(const _ExportKeyChoice(null)),
          child: const Text('不带密钥导出'),
        ),
        FilledButton(onPressed: _submit, child: const Text('导出')),
      ],
    );
  }
}

class _ImportKeyChoice {
  const _ImportKeyChoice({this.passphrase, this.skip = false});
  final String? passphrase;
  final bool skip;
}

/// 导入带密钥的备份时输入备份口令；可选择跳过（保留本机密钥）。
class _ImportKeyDialog extends StatefulWidget {
  const _ImportKeyDialog({this.error});
  final String? error;

  @override
  State<_ImportKeyDialog> createState() => _ImportKeyDialogState();
}

class _ImportKeyDialogState extends State<_ImportKeyDialog> {
  final _pass = TextEditingController();

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  void _submit() {
    if (_pass.text.isEmpty) return;
    Navigator.of(context).pop(_ImportKeyChoice(passphrase: _pass.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('输入备份口令'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '此备份包含口令保护的密码本密钥。输入导出时设置的口令以恢复密码本；'
              '在原设备上恢复时也可跳过，继续使用本机密钥。',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('import-key-pass'),
              controller: _pass,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                labelText: '备份口令',
                errorText: widget.error,
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(const _ImportKeyChoice(skip: true)),
          child: const Text('跳过密钥'),
        ),
        FilledButton(onPressed: _submit, child: const Text('导入')),
      ],
    );
  }
}
