import 'dart:async';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/search/vector_index.dart';
import 'package:creative_kb/features/kb/models/kb_schema.dart';
import 'package:creative_kb/features/kb/pages/kb_entry_detail_page.dart';
import 'package:creative_kb/features/kb/providers/kb_providers.dart';
import 'package:creative_kb/features/kb/services/kb_embedding_config.dart';
import 'package:creative_kb/features/kb/services/kb_entry_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gateway.dart';

class _PendingGateway extends FakeKbAiGateway {
  _PendingGateway() : super([]);

  final pending = Completer<List<double>>();

  @override
  Future<List<double>> embed({required String model, required String text}) {
    embedCalls++;
    return pending.future;
  }
}

class _PendingSave extends KbEntryService {
  _PendingSave(super.db);
  final pending = Completer<void>();
  int calls = 0;

  @override
  Future<List<String>> updateEntry(
    KbEntry row, {
    required List<String> related,
  }) async {
    calls++;
    await pending.future;
    return super.updateEntry(row, related: related);
  }
}

void main() {
  late AppDatabase db;
  late int id;
  setUp(() async {
    db = AppDatabase.inMemory();
    id = await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(entryName: '青云宗', categoryPath: '宗门'),
    );
  });
  tearDown(() => db.close());

  Future<void> pump(
    WidgetTester tester, {
    bool chatReady = false,
    FakeKbAiGateway? gateway,
    Future<KbEmbeddingConfig?> Function()? loadConfig,
    KbEntryService? entryService,
    Size size = const Size(1000, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          if (entryService != null)
            kbEntryServiceProvider.overrideWithValue(entryService),
          kbAiAvailableProvider.overrideWith((ref) => Stream.value(chatReady)),
          embeddingConfigProvider.overrideWith(
            (ref) =>
                loadConfig?.call() ??
                Future.value(
                  const KbEmbeddingConfig(
                    providerId: 1,
                    providerName: 'test',
                    model: 'current',
                  ),
                ),
          ),
          schemaRegistryProvider.overrideWith(
            (ref) async => [KbSchema.fallbackGeneral()],
          ),
          kbAiGatewayProvider.overrideWithValue(gateway ?? FakeKbAiGateway([])),
        ],
        child: MaterialApp(home: KbEntryDetailPage(entryId: id)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showVector(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('语义向量'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('取消编辑后可以再次编辑并安全离开，数据库保持原值', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '不应保存');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      '青云宗',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
    expect((await db.kbEntriesDao.byId(id))!.entryName, '青云宗');
  });

  testWidgets('保存期间禁用提交与取消，保存后可再次编辑并离开', (tester) async {
    final service = _PendingSave(db);
    await pump(tester, entryService: service);
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '新的青云宗');
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '取消'))
          .onPressed,
      isNull,
    );
    service.pending.complete();
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    expect((await db.kbEntriesDao.byId(id))!.entryName, '新的青云宗');
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('仅嵌入模型时详情可补向量，真实队列写入后显示完成', (tester) async {
    final gateway = FakeKbAiGateway([]);
    await pump(tester, gateway: gateway);
    await showVector(tester);
    expect(find.text('立即向量化'), findsOneWidget);
    await tester.ensureVisible(find.text('立即向量化'));
    await tester.tap(find.text('立即向量化'));
    await tester.pumpAndSettle();
    expect(gateway.embedCalls, 1);
    expect((await db.embeddingsDao.byEntry(id))?.model, 'current');
    expect(find.text('已向量化，可参与语义检索'), findsOneWidget);
  });

  testWidgets('保存失败保留编辑内容并恢复操作，数据库不被修改', (tester) async {
    final service = _PendingSave(db);
    await pump(tester, entryService: service);
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '未保存草稿');
    await tester.tap(find.text('保存'));
    await tester.pump();
    service.pending.completeError(StateError('模拟写入失败'));
    await tester.pumpAndSettle();
    expect(find.textContaining('保存失败：'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '保存'))
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      '未保存草稿',
    );
    expect((await db.kbEntriesDao.byId(id))!.entryName, '青云宗');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('提交保存后离开页面，延迟结果仍落库且不访问销毁的界面', (tester) async {
    final service = _PendingSave(db);
    await pump(tester, entryService: service);
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '已提交的草稿');
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    service.pending.complete();
    await tester.pumpAndSettle();
    expect((await db.kbEntriesDao.byId(id))!.entryName, '已提交的草稿');
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换嵌入模型后旧模型向量不会显示为当前已就绪', (tester) async {
    await db.embeddingsDao.upsert(
      entryId: id,
      model: 'old-model',
      dim: 2,
      vector: VectorCodec.encodeFloat32Le([1, 0]),
    );
    await pump(tester, chatReady: true);
    await showVector(tester);
    expect(find.text('已向量化，可参与语义检索'), findsNothing);
    expect(find.text('立即向量化'), findsOneWidget);
  });

  testWidgets('向量生成期间禁止重复入队并展示处理中状态，窄屏无溢出', (tester) async {
    final gateway = _PendingGateway();
    await pump(
      tester,
      chatReady: true,
      gateway: gateway,
      size: const Size(320, 568),
    );
    await showVector(tester);
    await tester.ensureVisible(find.text('立即向量化'));
    await tester.tap(find.text('立即向量化'));
    await tester.pump(const Duration(milliseconds: 150));
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '正在向量化'),
    );
    expect(button.onPressed, isNull);
    expect(gateway.embedCalls, 1);
    gateway.pending.complete([1, 0]);
    await tester.pumpAndSettle();
    expect((await db.embeddingsDao.byEntry(id))?.model, 'current');
    expect(tester.takeException(), isNull);
  });

  testWidgets('条目编辑清除向量后详情同步更新状态', (tester) async {
    await db.embeddingsDao.upsert(
      entryId: id,
      model: 'current',
      dim: 2,
      vector: VectorCodec.encodeFloat32Le([1, 0]),
    );
    await pump(tester, chatReady: true);
    await showVector(tester);
    expect(find.text('已向量化，可参与语义检索'), findsOneWidget);
    final entry = await db.kbEntriesDao.byId(id);
    await KbEntryService(db).updateEntry(
      entry!.copyWith(contentMd: '修改后的正文', updatedAt: DateTime.now()),
      related: [],
    );
    await tester.pumpAndSettle();
    expect(await db.embeddingsDao.byEntry(id), isNull);
    expect(find.text('已向量化，可参与语义检索'), findsNothing);
    expect(find.text('立即向量化'), findsOneWidget);
  });

  testWidgets('嵌入配置读取失败显示重试，恢复后可继续补向量', (tester) async {
    var failed = true;
    await pump(
      tester,
      loadConfig: () async {
        if (failed) throw StateError('模拟配置读取失败');
        return const KbEmbeddingConfig(
          providerId: 1,
          providerName: 'test',
          model: 'current',
        );
      },
    );
    await showVector(tester);
    expect(find.text('嵌入模型配置加载失败'), findsOneWidget);
    failed = false;
    await tester.ensureVisible(find.text('重试配置'));
    await tester.tap(find.text('重试配置'));
    await tester.pumpAndSettle();
    expect(find.text('立即向量化'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
