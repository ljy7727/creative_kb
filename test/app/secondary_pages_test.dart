// 二级页面：桌面与小屏手机下均能打开且不溢出。
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/features/books/pages/book_edit_page.dart';
import 'package:creative_kb/features/books/pages/book_reader_page.dart';
import 'package:creative_kb/features/books/pages/chapter_edit_page.dart';
import 'package:creative_kb/features/fragments/pages/fragment_detail_page.dart';
import 'package:creative_kb/features/kb/pages/kb_entry_detail_page.dart';
import 'package:creative_kb/features/kb/pages/kb_ingest_wizard_page.dart';
import 'package:creative_kb/features/kb/pages/kb_research_page.dart';
import 'package:creative_kb/features/kb/pages/kb_search_page.dart';
import 'package:creative_kb/features/memos/pages/memo_edit_page.dart';
import 'package:creative_kb/features/passwords/pages/password_edit_page.dart';
import 'package:creative_kb/features/prompts/pages/prompt_edit_page.dart';
import 'package:creative_kb/features/prompts/pages/prompt_generate_page.dart';
import 'package:creative_kb/features/prompts/pages/prompt_optimize_page.dart';
import 'package:creative_kb/features/settings/pages/schema_edit_page.dart';
import 'package:creative_kb/main.dart' show StartupFailureApp;
import 'package:creative_kb/shared/theme.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture.dart';
import 'sample_library.dart';

void main() {
  for (final size in const [Size(1200, 800), Size(360, 640)]) {
    testWidgets('二级页面不溢出 ${size.width.toInt()}', (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await loadCaptureFonts(tester);
      await seedSampleLibrary(db);
      for (final (code, name) in [('fast', '极速'), ('standard', '标准')]) {
        await db.intensityPresetsDao.insertIfAbsent(
          code: code,
          name: name,
          paramsJson: '{"temperature":0.7,"maxTokens":4096}',
          isBuiltin: true,
        );
      }
      await db.kbCategoriesDao.ensurePath('仙侠/宗门');
      final entryId = await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(
          entryName: '青云宗',
          categoryPath: '仙侠/宗门',
          summary: const Value('山门由护山大阵守护，门下设有掌门、长老与内外门弟子。'),
          contentMd: const Value('## 宗门组织\n\n以传承功法与护山大阵维系宗门。\n\n- 掌门\n- 长老'),
          tags: const Value('["宗门","正道"]'),
          related: const Value('["护山大阵"]'),
          extra: const Value('{"sect":"正道","level":9}'),
          credibility: const Value(Credibility.high),
        ),
      );
      final fragmentId = (await db.fragmentsDao.getAll()).first.id;
      final promptId = (await db.select(db.prompts).get()).first.id;
      final book = (await db.booksDao.getAll()).first;
      final memoId = (await db.memosDao.getAll()).first.id;
      for (final (i, title) in ['第一章 开场', '第二章 转折'].indexed) {
        await db.bookChaptersDao.add(
          BookChaptersCompanion.insert(
            bookId: -1,
            chapterIndex: i,
            title: title,
            content: const Value('雨停后，城墙上的灯一盏接一盏亮起。\n\n守夜人发现了旧时代的地图。'),
          ),
        );
      }
      final chapters = await db.bookChaptersDao.headsOf(-1);

      final pages = <String, Widget>{
        'fragment': FragmentDetailPage(fragmentId: fragmentId),
        'prompt-edit': const PromptEditPage(),
        'prompt-generate': const PromptGeneratePage(),
        'prompt-optimize': PromptOptimizePage(promptId: promptId),
        'kb-detail': KbEntryDetailPage(entryId: entryId),
        'kb-wizard': const KbIngestWizardPage(initialText: '青云宗是仙门之首。'),
        'kb-research': const KbResearchPage(),
        'kb-search': const KbSearchPage(),
        'schema': const SchemaEditPage(),
        'reader': BookReaderPage(chapters: chapters),
        'book-edit': const BookEditPage(),
        'chapter-edit': ChapterEditPage(bookId: book.id),
        'memo': MemoEditPage(memoId: memoId),
        'password': const PasswordEditPage(),
        'startup-failure': const StartupFailureApp(
          error: 'database is locked',
          dataFile: r'C:\数据\app.db',
        ),
      };
      final boundary = GlobalKey();
      for (final MapEntry(key: name, value: page) in pages.entries) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(name),
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: RepaintBoundary(
              key: boundary,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(dense: size.width >= 900),
                home: page,
              ),
            ),
          ),
        );
        // 部分页面有持续动画，按固定时间推进即可。
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull, reason: name);
        await capture(tester, boundary, 'page-$name-${size.width.toInt()}');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
