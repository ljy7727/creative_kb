import 'dart:async';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/search/vector_index.dart';
import 'package:creative_kb/features/kb/pages/kb_page.dart';
import 'package:creative_kb/features/kb/pages/kb_search_page.dart';
import 'package:creative_kb/features/kb/providers/kb_providers.dart';
import 'package:creative_kb/features/kb/services/kb_embedding_config.dart';
import 'package:creative_kb/features/kb/widgets/kb_widgets.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gateway.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.inMemory();
    for (final path in ['世界/宗门', '世界/人物', '世界外']) {
      await db.kbCategoriesDao.ensurePath(path);
    }
    for (var i = 0; i < 3; i++) {
      await db.kbEntriesDao.add(
        KbEntriesCompanion.insert(
          entryName: ['A宗门', 'B人物', 'C历史'][i],
          categoryPath: ['世界/宗门', '世界/人物', '世界外'][i],
          tags: Value(i == 0 ? '["正道", "宗门", "正道"]' : '[]'),
          createdAt: Value(DateTime(2026, 1, i + 1)),
          updatedAt: Value(DateTime(2026, 2, 3 - i)),
        ),
      );
    }
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, {Widget page = const KbPage()}) async {
    tester.view.physicalSize = const Size(1100, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> names(WidgetTester tester) => tester
      .widgetList<KbEntryTile>(find.byType(KbEntryTile))
      .map((tile) => tile.entry.entryName)
      .toList();

  testWidgets('排序改变实际顺序，关键词可清除且显示命中数', (tester) async {
    await pump(tester);
    expect(names(tester), ['A宗门', 'B人物', 'C历史']);
    await tester.tap(find.text('最近更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('最新入库').last);
    await tester.pumpAndSettle();
    expect(names(tester), ['C历史', 'B人物', 'A宗门']);
    await tester.tap(find.text('最新入库'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('名称排序').last);
    await tester.pumpAndSettle();
    expect(names(tester), ['A宗门', 'B人物', 'C历史']);
    await tester.enterText(find.byType(TextField), '正道');
    await tester.pumpAndSettle();
    expect(names(tester), ['A宗门']);
    expect(find.text('全部资料 · 1 / 3 条'), findsOneWidget);
    expect(find.text('#正道'), findsOneWidget);
    await tester.tap(find.byTooltip('清除关键词'));
    await tester.pumpAndSettle();
    expect(names(tester), hasLength(3));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('父分类包含全部子级但排除同名前缀，无结果可重置所有筛选', (tester) async {
    await pump(tester);
    await tester.tap(find.text('世界').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部世界'));
    await tester.pumpAndSettle();
    expect(names(tester), ['A宗门', 'B人物']);
    expect(find.text('世界 · 2 / 3 条'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.pumpAndSettle();
    expect(find.text('没有符合条件的条目'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '清除筛选').first);
    await tester.pumpAndSettle();
    expect(names(tester), hasLength(3));
    expect(find.text('全部资料 · 3 条收藏'), findsOneWidget);
  });

  testWidgets('仅嵌入模型配置也能语义召回无关键词命中的条目', (tester) async {
    final entry = (await db.kbEntriesDao.getAll()).first;
    await db.embeddingsDao.upsert(
      entryId: entry.id,
      model: 'embedding-only',
      dim: 2,
      vector: VectorCodec.encodeFloat32Le([1, 0]),
    );
    final gateway = FakeKbAiGateway([]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          embeddingConfigProvider.overrideWith(
            (ref) async => const KbEmbeddingConfig(
              providerId: 1,
              providerName: 'test',
              model: 'embedding-only',
            ),
          ),
          kbAiAvailableProvider.overrideWith((ref) => Stream.value(false)),
          kbAiGatewayProvider.overrideWithValue(gateway),
        ],
        child: const MaterialApp(home: KbSearchPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '护山大阵');
    await tester.tap(find.text('检索'));
    await tester.pumpAndSettle();
    expect(gateway.embedCalls, 1);
    expect(names(tester), ['A宗门']);
    expect(find.textContaining('未配置嵌入模型'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('等待嵌入设置时离开检索页不再访问已销毁的 ref', (tester) async {
    final pending = Completer<KbEmbeddingConfig?>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          embeddingConfigProvider.overrideWith((ref) => pending.future),
        ],
        child: const MaterialApp(home: KbSearchPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '宗门');
    await tester.tap(find.text('检索'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    pending.complete(null);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
