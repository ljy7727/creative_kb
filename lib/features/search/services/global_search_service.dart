// 跨模块全局搜索：灵感、提示词、资料、书籍（书名/章节）、备忘录。
// 密码本刻意不参与（避免在搜索结果中暴露敏感条目）。
// 多个关键词按空白切分，要求每个词都在该条记录的任一字段中出现（AND）；
// LIKE 输入按字面转义，结果标题命中优先，其次按更新时间倒序。
import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/db/like.dart';
import '../../../shared/text_match.dart';

enum GlobalSearchKind {
  fragment('灵感'),
  prompt('提示词'),
  kbEntry('资料'),
  book('书籍'),
  chapter('章节'),
  memo('备忘录');

  const GlobalSearchKind(this.label);
  final String label;
}

class GlobalSearchHit {
  const GlobalSearchHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.snippet,
    this.subtitle = '',
    this.parentId,
    this.titleMatched = false,
    this.updatedAt,
  });

  final GlobalSearchKind kind;
  final int id;
  final String title;
  final String snippet;

  /// 补充信息：资料分类、章节所属书名、提示词分类等。
  final String subtitle;

  /// 章节所属书籍 ID。
  final int? parentId;
  final bool titleMatched;
  final DateTime? updatedAt;
}

class GlobalSearchResult {
  const GlobalSearchResult(this.query, this.hits);

  final String query;
  final List<GlobalSearchHit> hits;

  bool get isEmpty => hits.isEmpty;

  Map<GlobalSearchKind, List<GlobalSearchHit>> get grouped {
    final map = <GlobalSearchKind, List<GlobalSearchHit>>{};
    for (final hit in hits) {
      (map[hit.kind] ??= []).add(hit);
    }
    return map;
  }
}

class GlobalSearchService {
  GlobalSearchService(this._db, {this.perKindLimit = 6});

  final AppDatabase _db;
  final int perKindLimit;

  static List<String> tokenize(String query) => query
      .trim()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toSet()
      .toList();

  Future<GlobalSearchResult> search(String query) async {
    final tokens = tokenize(query);
    if (tokens.isEmpty) return GlobalSearchResult(query, const []);
    final groups = await Future.wait([
      _fragments(tokens),
      _prompts(tokens),
      _kbEntries(tokens),
      _books(tokens),
      _chapters(tokens),
      _memos(tokens),
    ]);
    return GlobalSearchResult(query, [for (final g in groups) ...g]);
  }

  // ---------------------------------------------------------------------------

  static Expression<bool> _like(Expression<String> column, String token) =>
      column.like('%${escapeLike(token)}%', escapeChar: r'\');

  /// 每个 token 至少命中一列；全部 token 都需满足。
  static Expression<bool> _allTokens(
    List<String> tokens,
    List<Expression<String>> columns,
  ) {
    Expression<bool>? result;
    for (final token in tokens) {
      Expression<bool>? any;
      for (final column in columns) {
        final e = _like(column, token);
        any = any == null ? e : any | e;
      }
      result = result == null ? any! : result & any!;
    }
    return result!;
  }

  /// 标题命中的先取：否则会被 LIMIT 按时间或书序截掉。
  static OrderingTerm _titleFirst(
    List<String> tokens,
    Expression<String> title,
  ) => OrderingTerm.desc(_allTokens(tokens, [title]));

  static bool _containsAll(String text, List<String> tokens) {
    return tokens.every((t) => containsIgnoreCase(text, t));
  }

  static int _firstMatch(String text, List<String> tokens) {
    var at = -1;
    for (final token in tokens) {
      final i = indexOfIgnoreCase(text, token);
      if (i >= 0 && (at < 0 || i < at)) at = i;
    }
    return at;
  }

  /// 取首个命中词附近的片段，压缩空白；未命中时取开头。
  /// 只处理命中处前后一小段，整章十几万字也不会卡住界面。
  static String snippet(String text, List<String> tokens, {int radius = 36}) {
    final match = _firstMatch(text, tokens);
    final from = match < 0 ? 0 : (match - radius * 6).clamp(0, text.length);
    final to = ((match < 0 ? 0 : match) + radius * 12).clamp(0, text.length);
    final flat = safeSubstring(
      text,
      from,
      to,
    ).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.isEmpty) return '';
    final at = _firstMatch(flat, tokens);
    final start = at < 0 ? 0 : (at - radius).clamp(0, flat.length);
    final end = ((at < 0 ? 0 : at) + radius * 2).clamp(0, flat.length);
    return '${from + start > 0 ? '…' : ''}${safeSubstring(flat, start, end)}'
        '${end < flat.length || to < text.length ? '…' : ''}';
  }

  List<GlobalSearchHit> _rank(List<GlobalSearchHit> hits) {
    hits.sort((a, b) {
      if (a.titleMatched != b.titleMatched) return a.titleMatched ? -1 : 1;
      final at = a.updatedAt, bt = b.updatedAt;
      if (at == null || bt == null) return 0;
      return bt.compareTo(at);
    });
    return hits.take(perKindLimit).toList();
  }

  /// 多取一些候选再在内存里按“标题命中优先”排序。
  int get _candidateLimit => perKindLimit * 4;

  Future<List<GlobalSearchHit>> _fragments(List<String> tokens) async {
    final t = _db.fragments;
    final rows =
        await (_db.select(t)
              ..where((r) => _allTokens(tokens, [r.title, r.rawText]))
              ..orderBy([
                (r) => _titleFirst(tokens, r.title),
                (r) => OrderingTerm.desc(r.updatedAt),
              ])
              ..limit(_candidateLimit))
            .get();
    return _rank([
      for (final r in rows)
        GlobalSearchHit(
          kind: GlobalSearchKind.fragment,
          id: r.id,
          title: r.title.trim().isEmpty ? _firstLine(r.rawText) : r.title,
          snippet: snippet(r.rawText, tokens),
          titleMatched: _containsAll(r.title, tokens),
          updatedAt: r.updatedAt,
        ),
    ]);
  }

  Future<List<GlobalSearchHit>> _prompts(List<String> tokens) async {
    final t = _db.prompts;
    final rows =
        await (_db.select(t)
              ..where((r) => _allTokens(tokens, [r.title, r.body, r.category]))
              ..orderBy([
                (r) => _titleFirst(tokens, r.title),
                (r) => OrderingTerm.desc(r.createdAt),
              ])
              ..limit(_candidateLimit))
            .get();
    return _rank([
      for (final r in rows)
        GlobalSearchHit(
          kind: GlobalSearchKind.prompt,
          id: r.id,
          title: r.title,
          snippet: snippet(r.body, tokens),
          subtitle: r.category ?? '',
          titleMatched: _containsAll(r.title, tokens),
          updatedAt: r.createdAt,
        ),
    ]);
  }

  Future<List<GlobalSearchHit>> _kbEntries(List<String> tokens) async {
    final t = _db.kbEntries;
    final rows =
        await (_db.select(t)
              ..where(
                (r) => _allTokens(tokens, [
                  r.entryName,
                  r.summary,
                  r.contentMd,
                  r.tags,
                  r.categoryPath,
                ]),
              )
              ..orderBy([
                (r) => _titleFirst(tokens, r.entryName),
                (r) => OrderingTerm.desc(r.updatedAt),
              ])
              ..limit(_candidateLimit))
            .get();
    return _rank([
      for (final r in rows)
        GlobalSearchHit(
          kind: GlobalSearchKind.kbEntry,
          id: r.id,
          title: r.entryName,
          snippet: snippet(
            r.summary.trim().isNotEmpty && _containsAny(r.summary, tokens)
                ? r.summary
                : (r.contentMd.isEmpty ? r.summary : r.contentMd),
            tokens,
          ),
          subtitle: r.categoryPath,
          titleMatched: _containsAll(r.entryName, tokens),
          updatedAt: r.updatedAt,
        ),
    ]);
  }

  Future<List<GlobalSearchHit>> _books(List<String> tokens) async {
    final t = _db.books;
    final rows =
        await (_db.select(t)
              ..where((r) => _allTokens(tokens, [r.title, r.author]))
              ..orderBy([
                (r) => _titleFirst(tokens, r.title),
                (r) => OrderingTerm.desc(r.updatedAt),
              ])
              ..limit(_candidateLimit))
            .get();
    return _rank([
      for (final r in rows)
        GlobalSearchHit(
          kind: GlobalSearchKind.book,
          id: r.id,
          title: r.title,
          snippet: r.author.isEmpty ? '' : '作者：${r.author}',
          titleMatched: _containsAll(r.title, tokens),
          updatedAt: r.updatedAt,
        ),
    ]);
  }

  Future<List<GlobalSearchHit>> _chapters(List<String> tokens) async {
    final c = _db.bookChapters;
    final b = _db.books;
    final query = _db.select(c).join([innerJoin(b, b.id.equalsExp(c.bookId))])
      ..where(_allTokens(tokens, [c.title, c.content]))
      ..orderBy([
        _titleFirst(tokens, c.title),
        OrderingTerm.asc(c.bookId),
        OrderingTerm.asc(c.chapterIndex),
      ])
      ..limit(_candidateLimit);
    final rows = await query.get();
    final hits = <GlobalSearchHit>[];
    for (final row in rows) {
      final chapter = row.readTable(c);
      final book = row.readTable(b);
      hits.add(
        GlobalSearchHit(
          kind: GlobalSearchKind.chapter,
          id: chapter.id,
          parentId: book.id,
          title: chapter.title,
          subtitle: book.title,
          snippet: snippet(chapter.content, tokens),
          titleMatched: _containsAll(chapter.title, tokens),
        ),
      );
    }
    // 章节无更新时间：标题命中优先，其余保持书内顺序。
    final ordered = [
      ...hits.where((h) => h.titleMatched),
      ...hits.where((h) => !h.titleMatched),
    ];
    return ordered.take(perKindLimit).toList();
  }

  Future<List<GlobalSearchHit>> _memos(List<String> tokens) async {
    final t = _db.memos;
    final rows =
        await (_db.select(t)
              ..where((r) => _allTokens(tokens, [r.title, r.content]))
              ..orderBy([
                (r) => _titleFirst(tokens, r.title),
                (r) => OrderingTerm.desc(r.updatedAt),
              ])
              ..limit(_candidateLimit))
            .get();
    return _rank([
      for (final r in rows)
        GlobalSearchHit(
          kind: GlobalSearchKind.memo,
          id: r.id,
          title: r.title.trim().isEmpty ? _firstLine(r.content) : r.title,
          snippet: snippet(r.content, tokens),
          titleMatched: _containsAll(r.title, tokens),
          updatedAt: r.updatedAt,
        ),
    ]);
  }

  static bool _containsAny(String text, List<String> tokens) {
    return tokens.any((t) => containsIgnoreCase(text, t));
  }

  static String _firstLine(String text) {
    final line = text.trim().split('\n').first.trim();
    if (line.isEmpty) return '（无标题）';
    return line.length > 40 ? '${line.substring(0, 40)}…' : line;
  }
}
