// 章节阅读页（v0.7）：Markdown 渲染，只排版看得见的段落；
// 图片点击后进入全屏查看器（双指/滚轮缩放 + 拖动平移）。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/markdown_style.dart';
import '../../../shared/theme.dart';
import '../providers/books_providers.dart';

class BookReaderPage extends ConsumerStatefulWidget {
  const BookReaderPage({
    super.key,
    required this.chapters,
    this.initialIndex = 0,
  });

  final List<ChapterHead> chapters;
  final int initialIndex;

  @override
  ConsumerState<BookReaderPage> createState() => _BookReaderPageState();
}

class _BookReaderPageState extends ConsumerState<BookReaderPage> {
  static const _minFont = 14.0;
  static const _maxFont = 26.0;

  /// 字号在本次运行内对所有书生效。
  static double _fontSize = 17;

  final _scroll = ScrollController();
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.chapters.length || index == _index) return;
    setState(() => _index = index);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _showContents() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView.builder(
          // 打开目录时直接定位到当前章附近。
          controller: ScrollController(
            initialScrollOffset: (_index - 3).clamp(0, 1 << 20) * 48.0,
          ),
          itemExtent: 48,
          itemCount: widget.chapters.length,
          itemBuilder: (_, index) => ListTile(
            selected: index == _index,
            title: Text(
              widget.chapters[index].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.of(sheetContext).pop(index),
          ),
        ),
      ),
    );
    if (picked != null) _goTo(picked);
  }

  void _resize(double delta) =>
      setState(() => _fontSize = (_fontSize + delta).clamp(_minFont, _maxFont));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chapter = widget.chapters[_index];
    final last = widget.chapters.length - 1;
    final content = ref.watch(chapterContentProvider(chapter.id));
    final textStyle = theme.textTheme.bodyLarge?.copyWith(
      fontSize: _fontSize,
      height: 1.85,
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _goTo(_index - 1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _goTo(_index + 1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              chapter.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actionsPadding: const EdgeInsets.only(right: AppTheme.controlGap),
            actions: [
              IconButton(
                tooltip: '缩小字号',
                onPressed: _fontSize > _minFont ? () => _resize(-1) : null,
                icon: const Icon(Icons.text_decrease),
              ),
              IconButton(
                tooltip: '放大字号',
                onPressed: _fontSize < _maxFont ? () => _resize(1) : null,
                icon: const Icon(Icons.text_increase),
              ),
              if (last > 0)
                IconButton(
                  tooltip: '目录',
                  onPressed: _showContents,
                  icon: const Icon(Icons.format_list_bulleted),
                ),
            ],
          ),
          body: switch (content) {
            AsyncValue(:final value?) => _ChapterView(
              key: ValueKey(chapter.id),
              data: value,
              controller: _scroll,
              styleSheet: markdownStyle(theme).copyWith(
                p: textStyle,
                listBullet: textStyle,
                blockSpacing: AppTheme.sectionGap,
              ),
              sizedImageBuilder: (config) => _buildImage(context, config),
              footer: last > 0 ? _pager(theme, last) : null,
            ),
            AsyncError(:final error) => EmptyState(
              icon: Icons.error_outline,
              title: '这一章打不开',
              hint: '$error',
              actionLabel: '重试',
              onAction: () =>
                  ref.invalidate(chapterContentProvider(chapter.id)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }

  Widget _pager(ThemeData theme, int last) => Column(
    children: [
      const SizedBox(height: AppTheme.gutter),
      const Divider(),
      const SizedBox(height: AppTheme.controlGap),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton.icon(
            onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
            icon: const Icon(Icons.chevron_left),
            label: const Text('上一章'),
          ),
          Text(
            '${_index + 1} / ${last + 1}',
            style: theme.textTheme.labelSmall,
          ),
          TextButton.icon(
            onPressed: _index < last ? () => _goTo(_index + 1) : null,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right),
            label: const Text('下一章'),
          ),
        ],
      ),
    ],
  );

  Widget _buildImage(BuildContext context, MarkdownImageConfig config) {
    final source = config.uri.toString();
    final error = Container(
      padding: const EdgeInsets.all(AppTheme.gutter),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.broken_image_outlined, size: 36),
    );
    // 按显示宽度解码，几千像素宽的截图也不会占满内存；点开后看原图。
    final width =
        (_maxWidth.clamp(0, MediaQuery.sizeOf(context).width) *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    final Widget image;
    if (source.startsWith('assets/')) {
      image = Image.asset(
        source,
        fit: BoxFit.fitWidth,
        cacheWidth: width,
        errorBuilder: (_, _, _) => error,
      );
    } else if (source.startsWith('http://') || source.startsWith('https://')) {
      image = Image.network(
        source,
        fit: BoxFit.fitWidth,
        cacheWidth: width,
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

/// 正文最宽多少，再宽一行太长不好读。
const _maxWidth = 760.0;

/// 逐段懒排版的 Markdown。十几万字的章节一次排完要卡住好几秒。
class _ChapterView extends MarkdownWidget {
  const _ChapterView({
    super.key,
    required super.data,
    required this.controller,
    required super.styleSheet,
    required super.sizedImageBuilder,
    this.footer,
  }) : super(selectable: true);

  final ScrollController controller;
  final Widget? footer;

  @override
  Widget build(BuildContext context, List<Widget>? children) => LayoutBuilder(
    builder: (context, constraints) {
      final side = ((constraints.maxWidth - _maxWidth) / 2).clamp(
        0.0,
        double.infinity,
      );
      return ListView.builder(
        controller: controller,
        padding: AppTheme.readerPadding.add(
          EdgeInsets.symmetric(horizontal: side),
        ),
        itemCount: children!.length + (footer == null ? 0 : 1),
        itemBuilder: (_, index) =>
            index < children.length ? children[index] : footer,
      );
    },
  );
}
