// 书籍详情（v0.4）：书籍信息 + 章节列表；自建书籍可增删改章节。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../providers/books_providers.dart';
import 'book_edit_page.dart';
import 'book_reader_page.dart';
import 'chapter_edit_page.dart';

String bookKindLabel(String kind) => switch (kind) {
  'builtin' => '内置',
  'imported' => '导入',
  _ => '自建',
};

/// 章节正文的单行预览：去掉 Markdown 标记。只取开头一段，长章节不全量处理。
String chapterPreview(String content) {
  final head = content.length > 600 ? content.substring(0, 600) : content;
  final text = head
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '[图片]')
      .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'[#*>`]+|^\s*-\s', multiLine: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return text.isEmpty ? '（空章节）' : text;
}

class BookDetailPage extends StatelessWidget {
  const BookDetailPage({super.key, required this.bookId});

  final int bookId;

  @override
  Widget build(BuildContext context) => BookDetailView(bookId: bookId);
}

class BookDetailView extends ConsumerWidget {
  const BookDetailView({super.key, required this.bookId, this.onClose});

  final int bookId;
  final VoidCallback? onClose;

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _deleteChapter(
    BuildContext context,
    WidgetRef ref,
    BookChapterRow chapter,
  ) async {
    final confirmed = await confirmDanger(
      context,
      title: '删除本章？',
      message: '「${chapter.title}」将被删除，无法恢复。',
    );
    if (confirmed) {
      await ref.read(bookServiceProvider).deleteChapter(chapter.id);
    }
  }

  Future<void> _deleteBook(
    BuildContext context,
    WidgetRef ref,
    BookRow book,
  ) async {
    final confirmed = await confirmDanger(
      context,
      title: '删除书籍？',
      message: '「${book.title}」及其全部章节将被删除，无法恢复。',
    );
    if (!confirmed) return;
    await ref.read(bookServiceProvider).deleteBook(book.id);
    if (!context.mounted) return;
    if (onClose != null) {
      onClose!();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookAsync = ref.watch(bookByIdProvider(bookId));
    final chaptersAsync = ref.watch(bookChaptersStreamProvider(bookId));
    final book = bookAsync.value;
    final editable = book?.kind == 'self';
    final error = bookAsync.error ?? chaptersAsync.error;
    final chapters = chaptersAsync.value;

    final Widget body;
    if (error != null) {
      body = EmptyState(
        icon: Icons.error_outline,
        title: '书籍加载失败',
        hint: '$error',
        actionLabel: '重试',
        onAction: () {
          ref.invalidate(bookByIdProvider(bookId));
          ref.invalidate(bookChaptersStreamProvider(bookId));
        },
      );
    } else if (bookAsync.isLoading || chapters == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (book == null) {
      body = const EmptyState(icon: Icons.search_off, title: '书籍不存在或已被删除');
    } else {
      body = _content(context, ref, book, chapters);
    }

    return WorkspaceDetail(
      title: book?.title ?? '书籍',
      onClose: onClose,
      actions: [
        if (editable) ...[
          IconButton(
            tooltip: '添加章节',
            onPressed: () => _push(context, ChapterEditPage(bookId: bookId)),
            icon: const Icon(Icons.playlist_add),
          ),
          IconButton(
            tooltip: '编辑书籍信息',
            onPressed: () => _push(context, BookEditPage(book: book)),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
        IconButton(
          tooltip: '删除书籍',
          onPressed: book == null
              ? null
              : () => _deleteBook(context, ref, book),
          icon: const Icon(Icons.delete_outline),
        ),
      ],
      body: body,
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    BookRow book,
    List<BookChapterRow> chapters,
  ) {
    final theme = Theme.of(context);
    final editable = book.kind == 'self';
    // 章节可能上千，按需构建。
    return CustomScrollView(
      primary: false,
      slivers: [
        SliverPadding(
          padding: AppTheme.pagePadding,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (book.author.isNotEmpty) book.author,
                    bookKindLabel(book.kind),
                    '${chapters.length} 章',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                if (book.sourceUrl.isNotEmpty)
                  SelectableText(
                    book.sourceUrl,
                    maxLines: 1,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                if (chapters.isNotEmpty) ...[
                  const SizedBox(height: AppTheme.panelGap),
                  FilledButton.icon(
                    onPressed: () =>
                        _push(context, BookReaderPage(chapters: chapters)),
                    icon: const Icon(Icons.auto_stories_outlined),
                    label: const Text('从头阅读'),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (chapters.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              compact: true,
              icon: Icons.playlist_add,
              title: '还没有章节',
              hint: editable ? null : '这本书没有可读的内容。',
              actionLabel: editable ? '添加第一章' : null,
              onAction: () => _push(context, ChapterEditPage(bookId: bookId)),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.controlGap,
              0,
              AppTheme.controlGap,
              AppTheme.gutter,
            ),
            sliver: SliverList.builder(
              itemCount: chapters.length,
              itemBuilder: (context, index) {
                final chapter = chapters[index];
                return ListTile(
                  leading: SizedBox(
                    width: 28,
                    child: Text(
                      '${index + 1}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    chapterPreview(chapter.content),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _push(
                    context,
                    BookReaderPage(chapters: chapters, initialIndex: index),
                  ),
                  trailing: editable
                      ? PopupMenuButton<String>(
                          tooltip: '章节操作',
                          onSelected: (value) => value == 'edit'
                              ? _push(
                                  context,
                                  ChapterEditPage(
                                    bookId: bookId,
                                    chapter: chapter,
                                  ),
                                )
                              : _deleteChapter(context, ref, chapter),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('编辑')),
                            PopupMenuItem(value: 'delete', child: Text('删除')),
                          ],
                        )
                      : null,
                );
              },
            ),
          ),
      ],
    );
  }
}
