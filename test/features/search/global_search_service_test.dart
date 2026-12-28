import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/features/search/services/global_search_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late GlobalSearchService service;

  setUp(() async {
    db = AppDatabase.inMemory();
    service = GlobalSearchService(db);
    await db.fragmentsDao.add(
      FragmentsCompanion.insert(
        source: FragmentSource.manual,
        rawText: '守夜人在雨夜发现了旧地图，地图指向青云宗后山。',
        title: const Value('雨夜地图'),
      ),
    );
    await db.promptsDao.add(
      PromptsCompanion.insert(
        title: '宗门设定生成器',
        type: PromptType.novel,
        body: '请为修仙宗门生成组织结构，折扣 50% 的灵石。',
        category: const Value('世界观'),
      ),
    );
    await db.kbCategoriesDao.ensurePath('仙侠设定/势力宗门');
    await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(
        entryName: '青云宗',
        categoryPath: '仙侠设定/势力宗门',
        summary: const Value('山门由护山大阵守护。'),
        contentMd: const Value('## 宗门组织\n掌门、长老与内外门弟子。'),
      ),
    );
    await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(
        entryName: '护山大阵',
        categoryPath: '仙侠设定/阵法',
        summary: const Value('青云宗的守护阵法，500 年未破。'),
      ),
    );
    final bookId = await db.booksDao.add(
      BooksCompanion.insert(title: '山海手记', author: const Value('佚名')),
    );
    await db.bookChaptersDao.add(
      BookChaptersCompanion.insert(
        bookId: bookId,
        chapterIndex: 0,
        title: '第一章 入山',
        content: const Value('少年背着行囊走进青云宗的山门。'),
      ),
    );
    await db.memosDao.add(
      MemosCompanion.insert(
        title: const Value('周末待办'),
        content: const Value('整理青云宗人物表'),
      ),
    );
  });

  tearDown(() => db.close());

  test('跨模块检索：灵感、资料、章节、备忘录均可命中', () async {
    final result = await service.search('青云宗');
    final kinds = result.hits.map((h) => h.kind).toSet();
    expect(
      kinds,
      containsAll([
        GlobalSearchKind.fragment,
        GlobalSearchKind.kbEntry,
        GlobalSearchKind.chapter,
        GlobalSearchKind.memo,
      ]),
    );
    final chapter = result.hits.firstWhere(
      (h) => h.kind == GlobalSearchKind.chapter,
    );
    expect(chapter.subtitle, '山海手记');
    expect(chapter.parentId, isNotNull);
  });

  test('标题命中排在正文命中之前', () async {
    final result = await service.search('青云宗');
    final kb = result.grouped[GlobalSearchKind.kbEntry]!;
    expect(kb.map((h) => h.title), ['青云宗', '护山大阵']);
    expect(kb.first.titleMatched, isTrue);
    expect(kb.first.subtitle, '仙侠设定/势力宗门');
  });

  test('多个关键词须同时命中（AND），可跨字段', () async {
    final both = await service.search('雨夜 青云宗');
    expect(both.hits.single.kind, GlobalSearchKind.fragment);
    final none = await service.search('雨夜 不存在的词');
    expect(none.isEmpty, isTrue);
  });

  test('百分号与下划线按字面匹配', () async {
    final literal = await service.search('50%');
    expect(literal.hits.single.kind, GlobalSearchKind.prompt);
    final underscore = await service.search('_');
    expect(underscore.isEmpty, isTrue);
  });

  test('提示词分类与书籍作者可检索，空查询无结果', () async {
    final byCategory = await service.search('世界观');
    expect(byCategory.hits.single.kind, GlobalSearchKind.prompt);
    final byAuthor = await service.search('佚名');
    expect(byAuthor.hits.single.kind, GlobalSearchKind.book);
    expect((await service.search('   ')).isEmpty, isTrue);
  });

  test('每类结果数量受限', () async {
    for (var i = 0; i < 10; i++) {
      await db.memosDao.add(MemosCompanion.insert(content: Value('限额测试 $i')));
    }
    final limited = GlobalSearchService(db, perKindLimit: 3);
    final result = await limited.search('限额测试');
    expect(result.hits.length, 3);
  });

  test('片段截取命中位置附近并压缩空白', () {
    final text = '${'前' * 100}\n\n关键  词${'后' * 100}';
    final s = GlobalSearchService.snippet(text, ['关键'], radius: 5);
    expect(s, startsWith('…'));
    expect(s, endsWith('…'));
    expect(s, contains('关键 词'));
  });

  test('片段不会把表情符号切成半个，忽略大小写也能定位', () {
    for (var pad = 0; pad < 4; pad++) {
      final text = '${'a' * pad}${'😀' * 300}DeepSeek${'😀' * 300}';
      final s = GlobalSearchService.snippet(text, ['deepseek'], radius: 5);
      expect(s, contains('DeepSeek'));
      expect(s.runes.any((r) => r >= 0xD800 && r <= 0xDFFF), isFalse);
    }
  });

  test('标题命中不会被大量较新的正文命中挤掉', () async {
    await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(
        entryName: '灵气',
        categoryPath: '测试',
        updatedAt: Value(DateTime(2020)),
      ),
    );
    for (var i = 0; i < 40; i++) {
      await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(
          entryName: '条目$i',
          categoryPath: '测试',
          contentMd: const Value('提到灵气的正文'),
        ),
      );
    }
    final firstBook = await db.booksDao.add(
      BooksCompanion.insert(title: '第一本'),
    );
    for (var i = 0; i < 40; i++) {
      await db.bookChaptersDao.add(
        BookChaptersCompanion.insert(
          bookId: firstBook,
          chapterIndex: i,
          title: '第$i节',
          content: const Value('灵气充盈'),
        ),
      );
    }
    final secondBook = await db.booksDao.add(
      BooksCompanion.insert(title: '第二本'),
    );
    await db.bookChaptersDao.add(
      BookChaptersCompanion.insert(
        bookId: secondBook,
        chapterIndex: 0,
        title: '灵气复苏',
      ),
    );
    final groups = (await service.search('灵气')).grouped;
    expect(groups[GlobalSearchKind.kbEntry]!.first.title, '灵气');
    expect(groups[GlobalSearchKind.chapter]!.first.title, '灵气复苏');
  });
}
