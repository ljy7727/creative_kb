// 章节编辑（v0.4）：新建或修改章节（标题 + Markdown 正文）。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/theme.dart';
import '../providers/books_providers.dart';

class ChapterEditPage extends ConsumerStatefulWidget {
  const ChapterEditPage({super.key, required this.bookId, this.chapter});

  final int bookId;

  /// null = 新增章节；非空 = 编辑该章节。
  final BookChapterRow? chapter;

  @override
  ConsumerState<ChapterEditPage> createState() => _ChapterEditPageState();
}

class _ChapterEditPageState extends ConsumerState<ChapterEditPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.chapter?.title ?? '');
    _contentController = TextEditingController(
      text: widget.chapter?.content ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final service = ref.read(bookServiceProvider);
      final chapter = widget.chapter;
      if (chapter == null) {
        await service.addChapter(
          widget.bookId,
          title: _titleController.text,
          content: _contentController.text,
        );
      } else {
        await service.updateChapter(
          chapter.id,
          title: _titleController.text,
          content: _contentController.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(context, '保存失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedGuard(
      isDirty: () =>
          !_saving &&
          (_titleController.text != (widget.chapter?.title ?? '') ||
              _contentController.text != (widget.chapter?.content ?? '')),
      label: '章节',
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.chapter == null ? '添加章节' : '编辑章节'),
          actions: [
            Padding(
              padding: AppTheme.actionPadding,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? '保存中…' : '保存'),
              ),
            ),
          ],
        ),
        body: PageBody(
          maxWidth: 860,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: '章节标题（可不填）'),
            ),
            const SizedBox(height: AppTheme.panelGap),
            TextField(
              controller: _contentController,
              minLines: 14,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                labelText: '正文',
                helperText: '支持 Markdown 排版，例如 ## 小标题、**加粗**',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
