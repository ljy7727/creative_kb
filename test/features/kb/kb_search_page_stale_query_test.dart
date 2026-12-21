import 'dart:async';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/search/hybrid_search.dart';
import 'package:creative_kb/features/kb/pages/kb_search_page.dart';
import 'package:creative_kb/features/kb/providers/kb_providers.dart';
import 'package:creative_kb/features/kb/widgets/kb_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _PendingSearch extends HybridSearchService {
  _PendingSearch(super.db);

  final pending = Completer<HybridSearchResult>();

  @override
  Future<HybridSearchResult> search(
    String query, {
    HybridEmbedding? semantic,
    String? categoryPath,
    int limit = 30,
  }) => pending.future;
}

class _SequencedSearch extends HybridSearchService {
  _SequencedSearch(super.db);
  final requests = <String, Completer<HybridSearchResult>>{};

  @override
  Future<HybridSearchResult> search(
    String query, {
    HybridEmbedding? semantic,
    String? categoryPath,
    int limit = 30,
  }) => (requests[query] = Completer<HybridSearchResult>()).future;
}

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.inMemory();
    await db.kbCategoriesDao.ensurePath('目标/宗门');
    await db.kbCategoriesDao.ensurePath('其他');
    for (var i = 0; i < 35; i++) {
      await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(entryName: '山门$i', categoryPath: '其他'),
      );
    }
    await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(entryName: '山门目标', categoryPath: '目标/宗门'),
    );
  });
  tearDown(() => db.close());

  Future<void> pump(
    WidgetTester tester, {
    HybridSearchService? service,
    bool configFails = false,
  }) async {
    tester.view.physicalSize = const Size(1100, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          embeddingConfigProvider.overrideWith((ref) async {
            if (configFails) throw StateError('配置暂时不可读');
            return null;
          }),
          if (service != null)
            hybridSearchServiceProvider.overrideWithValue(service),
        ],
        child: const MaterialApp(home: KbSearchPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('旧检索未完成时可主动提交新词，旧请求结束不清除新请求的加载状态', (tester) async {
    final service = _SequencedSearch(db);
    await pump(tester, service: service);
    await tester.enterText(find.byType(TextField), '旧词');
    await tester.tap(find.text('检索'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '新词');
    await tester.pump();
    await tester.tap(find.text('检索'));
    await tester.pump();
    expect(service.requests.keys, containsAll(['旧词', '新词']));
    service.requests['旧词']!.complete(
      const HybridSearchResult(hits: [], semanticUsed: false, notice: '旧结果'),
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '检索'))
          .onPressed,
      isNull,
    );
    expect(find.text('旧结果'), findsNothing);
    service.requests['新词']!.complete(
      const HybridSearchResult(hits: [], semanticUsed: false, notice: '新结果'),
    );
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
  });

  testWidgets('嵌入配置读取失败仍能检索本地资料并说明降级原因', (tester) async {
    await pump(tester, configFails: true);
    await tester.enterText(find.byType(TextField), '山门目标');
    await tester.tap(find.text('检索'));
    await tester.pumpAndSettle();
    expect(find.text('检索失败'), findsNothing);
    expect(find.byType(KbEntryTile), findsOneWidget);
    expect(find.textContaining('已使用本地关键词检索'), findsOneWidget);
  });

  testWidgets('分类限制在结果截断前执行，分类内资料不会被全库前30条挤掉', (tester) async {
    await pump(tester);
    await tester.tap(find.text('目标'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('宗门'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '山门');
    await tester.tap(find.text('检索'));
    await tester.pumpAndSettle();
    final entries = tester.widgetList<KbEntryTile>(find.byType(KbEntryTile));
    expect(entries.map((tile) => tile.entry.entryName), ['山门目标']);
  });

  testWidgets('清空检索词后恢复浏览，不再显示上一次无结果提示', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '没有这条资料');
    await tester.tap(find.text('检索'));
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的资料'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的资料'), findsNothing);
    expect(find.byType(KbEntryTile), findsWidgets);
  });

  testWidgets('请求期间改词，迟到的旧结果不会冒充新词的结果', (tester) async {
    final service = _PendingSearch(db);
    await pump(tester, service: service);
    await tester.enterText(find.byType(TextField), '旧词');
    await tester.tap(find.text('检索'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '新词');
    service.pending.complete(
      const HybridSearchResult(
        hits: [],
        semanticUsed: false,
        notice: '旧词的迟到结果',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('旧词的迟到结果'), findsNothing);
    expect(find.text('没有匹配的资料'), findsNothing);
  });
}
