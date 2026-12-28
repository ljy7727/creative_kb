// 更新弹窗（设置页与启动自动检查共用）：
// 展示「当前版本 → 最新版本」与 Release Notes；Android 支持应用内下载 APK
// 并拉起系统安装器，桌面端打开 Release 页。
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/markdown_style.dart';
import 'update_checker.dart';
import 'update_downloader.dart';

/// 展示更新对话框。返回后由调用方决定是否继续其它流程。
Future<void> showUpdateDialog(BuildContext context, UpdateCheckResult result) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(result: result),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.result});

  final UpdateCheckResult result;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  final _progress = ValueNotifier<({double? value, String label})?>(null);
  String? _error;
  CancelToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    _progress.dispose();
    super.dispose();
  }

  bool get _isAndroid => UpdateChecker.isAndroidPlatform;

  Future<void> _openReleasePage() async {
    final url = UpdateChecker.downloadUrl(widget.result, isAndroid: _isAndroid);
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) setState(() => _error = '无法打开链接：$url');
    }
  }

  /// Android：下载 APK 到应用缓存目录 → 拉起系统安装器。
  /// 桌面：打开发布页（便携 zip 需手动替换）。
  Future<void> _installOrDownload() async {
    final url = widget.result.apkUrl;
    if (!_isAndroid || url == null) {
      await _openReleasePage();
      return;
    }
    setState(() {
      _downloading = true;
      _error = null;
    });
    _progress.value = null;
    final cancelToken = _cancelToken = CancelToken();
    // 接收超时指多久收不到新数据；卡住就断开重连，从断点继续。
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    try {
      final file = await UpdateDownloader(dio).download(
        url: url,
        sha256Url: widget.result.apkSha256Url,
        version: '${widget.result.latestVersion ?? 'update'}',
        directory: await getTemporaryDirectory(),
        cancelToken: cancelToken,
        onProgress: _showProgress,
      );
      if (!mounted) return;
      final opened = await OpenFilex.open(file.path);
      if (!mounted) return;
      if (opened.type == ResultType.done) {
        Navigator.of(context).pop();
      } else {
        setState(
          () => _error = '无法拉起安装器（${opened.message}）。APK 已保存：${file.path}',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is DioException
            ? CancelToken.isCancel(e)
                  ? '已暂停，下次会接着下。'
                  : '网络不稳定，下载中断。已下载的部分会保留，再点一次接着下。'
            : '下载失败：$e',
      );
    } finally {
      dio.close(force: true);
      if (mounted) setState(() => _downloading = false);
    }
  }

  /// 每秒会收到几百次通知，显示的数字变了才刷新。
  void _showProgress(int received, int total) {
    if (!mounted) return;
    String mb(int bytes) => (bytes / 1048576).toStringAsFixed(1);
    _progress.value = (
      value: total > 0 ? (received * 100 ~/ total) / 100 : null,
      label: total > 0
          ? '${mb(received)} / ${mb(total)} MB'
          : '${mb(received)} MB',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = widget.result;
    final notes = result.releaseNotes?.trim() ?? '';
    return PopScope(
      canPop: !_downloading,
      child: _buildDialog(context, theme, result, notes),
    );
  }

  Widget _buildDialog(
    BuildContext context,
    ThemeData theme,
    UpdateCheckResult result,
    String notes,
  ) {
    return AlertDialog(
      title: Text('发现新版本 ${result.tagName ?? ''}'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '当前版本 ${result.currentVersion} → '
              '最新版本 ${result.latestVersion ?? ''}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            if (notes.isEmpty)
              const Text('（无 Release Notes）')
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: SingleChildScrollView(
                  child: MarkdownBody(
                    data: notes,
                    styleSheet: markdownStyle(theme),
                  ),
                ),
              ),
            if (_downloading) ...[
              const SizedBox(height: 16),
              ValueListenableBuilder(
                valueListenable: _progress,
                builder: (_, progress, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    LinearProgressIndicator(value: progress?.value),
                    Text(
                      progress == null ? '正在连接…' : '正在下载 ${progress.label}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _downloading
              ? () => _cancelToken?.cancel()
              : () => Navigator.of(context).pop(),
          child: Text(_downloading ? '暂停下载' : '稍后再说'),
        ),
        FilledButton(
          onPressed: _downloading ? null : _installOrDownload,
          child: Text(_isAndroid && result.apkUrl != null ? '下载并安装' : '前往下载'),
        ),
      ],
    );
  }
}
