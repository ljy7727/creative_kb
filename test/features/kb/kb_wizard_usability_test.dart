import 'dart:async';
import 'dart:io';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/core/seed/app_seeder.dart';
import 'package:creative_kb/features/kb/models/kb_ingest_models.dart';
import 'package:creative_kb/features/kb/models/kb_schema.dart';
import 'package:creative_kb/features/kb/pages/kb_ingest_wizard_page.dart';
import 'package:creative_kb/features/kb/providers/kb_providers.dart';
import 'package:creative_kb/features/kb/services/kb_ingest_task.dart';
import 'package:creative_kb/features/kb/services/schema_registry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gateway.dart';
import 'kb_wizard_flow_test.dart' show qingyunResponse;

class _PendingIngestTask extends KbIngestTask {
  _PendingIngestTask(super.db, this.pending)
    : super(
        gateway: FakeKbAiGateway(const []),
        loadSchemas: () async => const [],
      );

  final Completer<KbIngestOutcome> pending;

  @override
  Future<KbIngestOutcome> run({
    required String rawText,
    required IntensityParams intensity,
    int? minMaxTokens,
    bool Function()? isCancelled,
  }) => pending.future;
}

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late List<KbSchema> schemas;

  setUp(() async {
    // Match the flow fixture: real database, preloaded schemas, no widget-time I/O.
    tempDir = await Directory.systemTemp.createTemp('kb_wizard_usability_');
    db = AppDatabase.inMemory();
    await AppSeeder(db, appDirResolver: () async => tempDir).run();
    schemas = await SchemaRegistry(
      Directory('${tempDir.path}${Platform.pathSeparator}schemas'),
    ).load();
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> pumpWizard(
    WidgetTester tester, {
    String initialText = '青云宗的护山大阵。',
    KbIngestResult? precomputed,
    Future<List<KbSchema>>? pendingSchemas,
    KbIngestTask? task,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          schemaRegistryProvider.overrideWith(
            (ref) => pendingSchemas ?? Future.value(schemas),
          ),
          kbAiAvailableProvider.overrideWithValue(const AsyncValue.data(true)),
          kbAiGatewayProvider.overrideWithValue(
            FakeKbAiGateway([qingyunResponse]),
          ),
          if (task != null) kbIngestTaskProvider.overrideWithValue(task),
        ],
        child: MaterialApp(
          home: KbIngestWizardPage(
            initialText: initialText,
            precomputed: precomputed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void smallScreen(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
  }

  Future<void> tapVisible(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  const duplicateDraft = KbIngestResult(
    cleaned: '资料',
    proposedCategory: '未分类',
    proposedSchemaId: KbSchema.generalSchemaId,
    entries: [KbIngestEntry(entryName: '已有资料', contentMd: '新正文')],
  );

  testWidgets('入库映射提前指出库内重名，修改名称后可完成入库且保留旧条目', (tester) async {
    final originalId = await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(entryName: '已有资料', categoryPath: '旧分类'),
    );
    await pumpWizard(tester, precomputed: duplicateDraft);
    final next = find.widgetWithText(FilledButton, '下一步：预览');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await tester.scrollUntilVisible(
      find.textContaining('库内已存在同名条目'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.textContaining('库内已存在同名条目'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(TextFormField, '条目名称 *'),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.enterText(find.byType(TextFormField).first, '新的资料');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
    await tapVisible(tester, next);
    await tapVisible(tester, find.text('下一步：入库'));
    await tapVisible(tester, find.text('确认入库'));
    expect(find.text('入库完成'), findsOneWidget);
    expect((await db.kbEntriesDao.byId(originalId))!.categoryPath, '旧分类');
    expect((await db.kbEntriesDao.byName('新的资料'))!.contentMd, '新正文');
  });

  testWidgets('映射中库内出现同名条目会同步阻止推进，移除冲突后自动恢复', (tester) async {
    await pumpWizard(tester, precomputed: duplicateDraft);
    final next = find.widgetWithText(FilledButton, '下一步：预览');
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
    final conflictId = await db.kbEntriesDao.add(
      KbEntriesCompanion.insert(entryName: '已有资料', categoryPath: '未分类'),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await db.kbEntriesDao.remove(conflictId);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
  });

  testWidgets('320x568 空白输入禁止推进，键盘下输入与主要操作可达', (tester) async {
    smallScreen(tester);
    await pumpWizard(tester, initialText: '');
    final next = find.widgetWithText(FilledButton, '下一步：AI 整理');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await tester.enterText(find.byType(TextField), ' \n\t ');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '青云宗资料');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    await tapVisible(tester, next);
    await tapVisible(tester, find.text('跳过 AI，手动整理'));
    expect(find.text('条目 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tapVisible(tester, find.text('下一步：预览'));
    expect(find.text('第 4 步：预览确认'), findsOneWidget);
    await tapVisible(tester, find.text('下一步：入库'));
    await tapVisible(tester, find.text('确认入库'));
    expect(find.text('入库完成'), findsOneWidget);
    await tester.ensureVisible(find.text('完成'));
    expect(find.text('完成').hitTestable(), findsOneWidget);
    expect(await db.kbEntriesDao.byName('未命名条目'), isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x568 多条长校验消息随表单滚动，未勾选条目禁止推进', (tester) async {
    smallScreen(tester);
    final longSchema = KbSchema(
      id: 'long',
      name: '包含较长名称的资料字段校验模板',
      fields: [
        for (var i = 0; i < 12; i++)
          KbSchemaField(
            key: 'required_$i',
            label: '第 $i 项需要补充的详细来源与说明',
            required: true,
          ),
      ],
    );
    schemas = [...schemas, longSchema];
    await pumpWizard(
      tester,
      precomputed: const KbIngestResult(
        cleaned: '资料',
        proposedCategory: '未分类',
        proposedSchemaId: 'long',
        entries: [KbIngestEntry(entryName: '需要补全字段的资料条目')],
      ),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    final next = find.widgetWithText(FilledButton, '下一步：预览');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    final summary = find.textContaining('「需要补全字段的资料条目」：');
    await tester.scrollUntilVisible(
      summary,
      180,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 35,
    );
    expect(summary, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('手动加一条'),
      -180,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 35,
    );
    await tapVisible(tester, find.text('手动加一条'));
    await tester.scrollUntilVisible(
      find.text('条目 2'),
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 35,
    );
    expect(find.text('条目 2'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // A fresh valid draft allows progression, but unchecking its only entry does not.
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpWizard(
      tester,
      precomputed: KbIngestParser.parse(qingyunResponse),
    );
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
    await tapVisible(tester, find.byType(Checkbox));
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x568 预览编辑弹窗在键盘下可编辑并保存长正文', (tester) async {
    smallScreen(tester);
    await pumpWizard(
      tester,
      precomputed: KbIngestParser.parse(qingyunResponse),
    );
    await tapVisible(tester, find.text('下一步：预览'));
    await tapVisible(tester, find.byTooltip('编辑'));
    final content = find.widgetWithText(TextField, '正文（Markdown）');
    final newContent = List.filled(30, '更新后的长正文').join('\n');
    await tester.ensureVisible(content);
    await tester.enterText(content, newContent);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tapVisible(tester, find.text('保存'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('更新后的长正文'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final fail in [false, true]) {
    testWidgets('手动整理等待 Schema 时退出，延迟${fail ? '失败' : '成功'}不更新已销毁页面', (
      tester,
    ) async {
      final pending = Completer<List<KbSchema>>();
      await pumpWizard(tester, pendingSchemas: pending.future);
      await tapVisible(tester, find.text('下一步：AI 整理'));
      await tester.tap(find.text('跳过 AI，手动整理'));
      await tester.pump();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, '跳过 AI，手动整理'),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(const MaterialApp(home: Text('已退出')));
      if (fail) {
        pending.completeError(StateError('模板加载失败'));
      } else {
        pending.complete(schemas);
      }
      await tester.pumpAndSettle();
      expect(find.text('已退出'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('AI 等待期间退出，延迟结果不会重新打开映射或更新已销毁页面', (tester) async {
    final pending = Completer<KbIngestOutcome>();
    await pumpWizard(tester, task: _PendingIngestTask(db, pending));
    await tapVisible(tester, find.text('下一步：AI 整理'));
    await tester.tap(find.text('用 AI 整理'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: Text('已退出')));
    pending.complete(
      KbIngestOutcome(result: KbIngestParser.parse(qingyunResponse)),
    );
    await tester.pumpAndSettle();
    expect(find.text('已退出'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('预置结果等待 Schema 时退出，完成后不更新页面', (tester) async {
    final pending = Completer<List<KbSchema>>();
    await pumpWizard(
      tester,
      pendingSchemas: pending.future,
      precomputed: KbIngestParser.parse(qingyunResponse),
    );
    await tester.pumpWidget(const MaterialApp(home: Text('已退出')));
    pending.complete(schemas);
    await tester.pumpAndSettle();
    expect(find.text('已退出'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
