part of '../database.dart';

/// 章节列表用的摘要：不含正文全文，几百万字的书也能很快列出来。
class ChapterHead {
  const ChapterHead({required this.id, required this.title, this.head = ''});

  final int id;
  final String title;

  /// 正文开头，供列表预览。
  final String head;
}

/// book_chapters 表 DAO：按 chapterIndex 升序。
@DriftAccessor(tables: [BookChapters])
class BookChaptersDao extends DatabaseAccessor<AppDatabase>
    with _$BookChaptersDaoMixin {
  BookChaptersDao(super.db);

  Future<List<BookChapterRow>> byBook(int bookId) =>
      (select(bookChapters)
            ..where((t) => t.bookId.equals(bookId))
            ..orderBy([(t) => OrderingTerm.asc(t.chapterIndex)]))
          .get();

  /// 预览只显示一行，去掉标记后也用不到更多。
  static const headLength = 600;

  Selectable<ChapterHead> _heads(int bookId) {
    final head = bookChapters.content.substr(1, headLength);
    final query = selectOnly(bookChapters)
      ..addColumns([bookChapters.id, bookChapters.title, head])
      ..where(bookChapters.bookId.equals(bookId))
      ..orderBy([OrderingTerm.asc(bookChapters.chapterIndex)]);
    return query.map(
      (row) => ChapterHead(
        id: row.read(bookChapters.id)!,
        title: row.read(bookChapters.title)!,
        head: row.read(head) ?? '',
      ),
    );
  }

  Future<List<ChapterHead>> headsOf(int bookId) => _heads(bookId).get();

  Stream<List<ChapterHead>> watchHeads(int bookId) => _heads(bookId).watch();

  Future<BookChapterRow?> byId(int id) =>
      (select(bookChapters)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> add(BookChaptersCompanion entry) =>
      into(bookChapters).insert(entry);

  Future<void> updateRow(BookChapterRow row) =>
      update(bookChapters).replace(row);

  Future<void> deleteById(int id) =>
      (delete(bookChapters)..where((t) => t.id.equals(id))).go();

  /// 追加章节时取下一个下标。
  Future<int> nextIndex(int bookId) async {
    final last = bookChapters.chapterIndex.max();
    final query = selectOnly(bookChapters)
      ..addColumns([last])
      ..where(bookChapters.bookId.equals(bookId));
    final value = (await query.getSingle()).read(last);
    return value == null ? 0 : value + 1;
  }
}
