// 章节阅读页（v0.7）：Markdown 渲染、整页可滚动；
// 图片点击后进入全屏查看器（双指/滚轮缩放 + 拖动平移）。
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../../shared/theme.dart';

class BookReaderPage extends StatelessWidget {
  const BookReaderPage({super.key, required this.title, required this.content});

  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          // MarkdownBody 本身不滚动，必须包在滚动容器里（否则长章节无法下滑）。
          child: SingleChildScrollView(
            padding: AppTheme.readerPadding,
            child: MarkdownBody(
              data: content,
              styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                  .copyWith(
                    p: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(height: 1.8),
                    blockSpacing: AppTheme.sectionGap,
                  ),
              selectable: true,
              sizedImageBuilder: (config) => _buildImage(context, config),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context, MarkdownImageConfig config) {
    final source = config.uri.toString();
    final error = Container(
      padding: const EdgeInsets.all(AppTheme.gutter),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.broken_image_outlined, size: 36),
    );
    final Widget image;
    if (source.startsWith('assets/')) {
      image = Image.asset(
        source,
        fit: BoxFit.fitWidth,
        errorBuilder: (_, _, _) => error,
      );
    } else if (source.startsWith('http://') || source.startsWith('https://')) {
      image = Image.network(
        source,
        fit: BoxFit.fitWidth,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : const Padding(
                padding: AppTheme.pagePadding,
                child: Center(child: CircularProgressIndicator()),
              ),
        errorBuilder: (_, _, _) => error,
      );
    } else {
      image = error;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.panelGap),
      child: GestureDetector(
        onTap: () => _openViewer(context, source),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            image,
            Container(
              margin: const EdgeInsets.all(AppTheme.controlGap),
              padding: const EdgeInsets.all(AppTheme.smallGap),
              decoration: BoxDecoration(
                color: AppTheme.viewerBackground.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: const Icon(
                Icons.zoom_in,
                size: 16,
                color: AppTheme.viewerForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 全屏图片查看器：InteractiveViewer 支持缩放与拖动。
  void _openViewer(BuildContext context, String source) {
    final Widget image = source.startsWith('assets/')
        ? Image.asset(
            source,
            errorBuilder: (_, _, _) => const Icon(
              Icons.broken_image_outlined,
              color: AppTheme.viewerForeground,
              size: 48,
            ),
          )
        : Image.network(
            source,
            errorBuilder: (_, _, _) => const Icon(
              Icons.broken_image_outlined,
              color: AppTheme.viewerForeground,
              size: 48,
            ),
          );
    showDialog<void>(
      context: context,
      barrierColor: AppTheme.viewerBackground,
      builder: (dialogContext) => Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 6,
              boundaryMargin: const EdgeInsets.all(80),
              child: Center(child: image),
            ),
          ),
          Positioned(
            top: AppTheme.controlGap,
            right: AppTheme.controlGap,
            child: SafeArea(
              child: IconButton(
                tooltip: '关闭',
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.close, color: AppTheme.viewerForeground),
              ),
            ),
          ),
          const Positioned(
            bottom: AppTheme.sectionGap,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Text(
                '双指缩放 / 拖动查看',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.viewerForeground,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
