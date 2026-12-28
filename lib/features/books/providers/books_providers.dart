import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/db/database_provider.dart';
import '../services/book_import_service.dart';
import '../services/book_service.dart';

final booksDaoProvider = Provider<BooksDao>(
  (ref) => ref.watch(appDatabaseProvider).booksDao,
);

final bookChaptersDaoProvider = Provider<BookChaptersDao>(
  (ref) => ref.watch(appDatabaseProvider).bookChaptersDao,
);

final booksStreamProvider = StreamProvider<List<BookRow>>(
  (ref) => ref.watch(booksDaoProvider).watchAll(),
);

final bookByIdProvider = StreamProvider.family<BookRow?, int>(
  (ref, bookId) => ref.watch(booksDaoProvider).watchById(bookId),
);

final bookChaptersStreamProvider =
    StreamProvider.family<List<ChapterHead>, int>(
      (ref, bookId) => ref.watch(bookChaptersDaoProvider).watchHeads(bookId),
    );

/// 一章的正文；翻到哪章读哪章，离开后释放。
final chapterContentProvider = FutureProvider.autoDispose.family<String, int>(
  (ref, chapterId) async =>
      (await ref.watch(bookChaptersDaoProvider).byId(chapterId))?.content ?? '',
);

final bookServiceProvider = Provider<BookService>(
  (ref) => BookService(ref.watch(appDatabaseProvider)),
);

final bookImportServiceProvider = Provider<BookImportService>(
  (ref) => BookImportService(),
);
