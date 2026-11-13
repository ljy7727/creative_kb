import 'dart:io';

import 'package:drift/native.dart';

import '../../../core/db/database.dart';

// A snapshot has an independent executor and must never reuse the live database.
class _SnapshotDatabase extends AppDatabase {
  _SnapshotDatabase(super.executor);
}

/// Read the completed SQLite snapshot so both export formats describe one state.
Future<Map<String, String>> markdownFromSnapshot(File snapshot) async {
  final db = _SnapshotDatabase(
    NativeDatabase(
      snapshot,
      enableMigrations: false,
      setup: (database) => database.execute('PRAGMA query_only = ON'),
    ),
  );
  try {
    return await buildMarkdownArchive(db);
  } finally {
    await db.close();
  }
}

Future<Map<String, String>> buildMarkdownArchive(AppDatabase db) async {
  final files = <String, String>{};
  // Stable numeric filenames avoid collisions and user-controlled archive paths.
  for (final entry in await db.kbEntriesDao.getAll()) {
    files['markdown/kb/${entry.id}.md'] =
        '# ${entry.entryName}\n\n'
        '> 分类：${entry.categoryPath}\n\n${entry.summary}\n\n'
        '${entry.contentMd}\n\n## 扩展字段\n\n${entry.extra}\n\n'
        '## 关联条目\n\n${entry.related}\n';
  }
  for (final fragment in await db.fragmentsDao.getAll()) {
    files['markdown/fragments/${fragment.id}.md'] =
        '# ${fragment.title.isEmpty ? '未命名灵感' : fragment.title}\n\n'
        '${fragment.rawText}\n'
        '${fragment.optimizedJson == null ? '' : '\n## AI 整理\n\n${fragment.optimizedJson}\n'}';
  }
  for (final prompt in await db.select(db.prompts).get()) {
    files['markdown/prompts/${prompt.id}.md'] =
        '# ${prompt.title}\n\n${prompt.body}\n';
  }
  for (final memo in await db.memosDao.getAll()) {
    files['markdown/memos/${memo.id}.md'] =
        '# ${memo.title}\n\n${memo.content}\n';
  }
  for (final book in await db.booksDao.getAll()) {
    final chapters = await db.bookChaptersDao.byBook(book.id);
    files['markdown/books/${book.id}.md'] =
        '# ${book.title}\n\n'
        '${book.author}\n\n'
        '${chapters.map((chapter) => '## ${chapter.title}\n\n${chapter.content}\n').join('\n')}';
  }
  return files;
}
