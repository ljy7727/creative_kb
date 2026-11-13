import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/features/settings/services/backup_service.dart';
import 'package:creative_kb/features/settings/services/markdown_export.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('全量包包含可读文档，与SQLite快照一致，不导出密码或Key为明文', () async {
    final dir = await Directory.systemTemp.createTemp('kb_markdown_export');
    final db = AppDatabase.inMemory();
    try {
      await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(
          entryName: '../../同名条目',
          categoryPath: '仙侠/宗门',
          summary: const Value('护山大阵'),
          contentMd: const Value('## 组织\n掌门与长老'),
        ),
      );
      await db.fragmentsDao.add(
        FragmentsCompanion.insert(
          source: FragmentSource.manual,
          rawText: '城墙上的守夜人',
        ),
      );
      await db.promptsDao.add(
        PromptsCompanion.insert(
          title: '人物生成',
          type: PromptType.novel,
          body: '描写{{人物}}',
        ),
      );
      await db.memosDao.add(
        MemosCompanion.insert(
          title: const Value('今日计划'),
          content: const Value('完善人物关系'),
        ),
      );
      final book = await db.booksDao.add(BooksCompanion.insert(title: '设定集'));
      await db.bookChaptersDao.add(
        BookChaptersCompanion.insert(
          bookId: book,
          chapterIndex: 0,
          title: '第一章',
          content: const Value('初入山门'),
        ),
      );
      await db
          .into(db.passwordEntries)
          .insert(
            PasswordEntriesCompanion.insert(
              name: '不可进入Markdown的密码名',
              fieldsEnc: 'ciphertext-only',
            ),
          );
      final service = BackupService(
        dbFile: File('${dir.path}/unused.db'),
        schemasDir: Directory('${dir.path}/schemas'),
        exportsDir: Directory('${dir.path}/exports'),
        markdownExporter: markdownFromSnapshot,
        snapshotDb: (target) async {
          final path = target.path.replaceAll("'", "''");
          await db.customStatement("VACUUM INTO '$path'");
          // A later edit must not leak into the already frozen Markdown export.
          await db.kbEntriesDao.add(
            KbEntriesCompanion.insert(
              entryName: '快照之后的新条目',
              categoryPath: '未分类',
            ),
          );
        },
      );
      final zip = await service.exportTo(service.exportsDir);
      final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
      final documents = archive.files
          .where((file) => file.name.startsWith('markdown/'))
          .toList();
      expect(documents, hasLength(5));
      expect(
        documents.map((file) => file.name),
        containsAll([
          'markdown/kb/1.md',
          'markdown/fragments/1.md',
          'markdown/prompts/1.md',
          'markdown/memos/1.md',
          'markdown/books/1.md',
        ]),
      );
      final combined = documents
          .map((file) => utf8.decode(file.content))
          .join('\n');
      expect(combined, contains('护山大阵'));
      expect(combined, contains('初入山门'));
      expect(combined, contains('{{人物}}'));
      expect(combined, isNot(contains('快照之后的新条目')));
      expect(combined, isNot(contains('不可进入Markdown的密码名')));
      expect(combined, isNot(contains('ciphertext-only')));
      expect(documents.any((file) => file.name.contains('..')), isFalse);
    } finally {
      await db.close();
      await dir.delete(recursive: true);
    }
  });
}
