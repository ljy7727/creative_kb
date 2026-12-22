// 用量看板 widget 测试：汇总卡片/图表/明细渲染、空态、费用 "—" 列。
import 'dart:async';

import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/db/database_provider.dart';
import 'package:creative_kb/features/usage/pages/usage_page.dart';
import 'package:creative_kb/features/usage/providers/usage_providers.dart';
import 'package:creative_kb/shared/theme.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedRows() async {
    await db.usageLogDao.add(
      UsageLogsCompanion.insert(
        module: 'fragments',
        taskType: 'optimize',
        providerName: 'DeepSeek',
        model: 'deepseek-chat',
        status: UsageStatus.ok,
        presetCode: const Value('fast'),
        inputTokens: const Value(1000),
        outputTokens: const Value(500),
        costEstimate: const Value(0.006),
        durationMs: const Value(800),
      ),
    );
    await db.usageLogDao.add(
      UsageLogsCompanion.insert(
        module: 'kb',
        taskType: 'ingest',
        providerName: '',
        model: '',
        status: UsageStatus.blocked,
        error: const Value('当日额度已用尽'),
      ),
    );
  }

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: UsagePage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('渲染汇总卡片、双图表与明细表（费用无价显示 —）', (tester) async {
    await seedRows();
    await pumpPage(tester);

    expect(find.text('用量统计'), findsOneWidget);
    expect(find.text('今日用量（token）'), findsOneWidget);
    expect(find.text('累计用量（token）'), findsOneWidget);
    // 今日 1000+500=1500，累计相同。
    expect(find.text('1,500'), findsNWidgets(2));
    expect(find.text('各功能的输出 token'), findsOneWidget);
    expect(find.text('各模型的输出 token'), findsOneWidget);
    expect(find.textContaining('最近明细'), findsOneWidget);
    // 明细行与状态 chips。
    expect(find.text('deepseek-chat'), findsWidgets);
    expect(find.text('已拦截'), findsWidgets);
    expect(find.text('成功'), findsWidgets);
    // 被拦截行无模型无价格 → 两处 "—"。
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('空库显示空态引导', (tester) async {
    await pumpPage(tester);
    expect(find.text('暂无用量记录'), findsOneWidget);
  });

  testWidgets('只有零 token 的拦截记录仍展示明细', (tester) async {
    await db.usageLogDao.add(
      UsageLogsCompanion.insert(
        module: 'kb',
        taskType: 'ingest',
        providerName: '',
        model: '',
        status: UsageStatus.blocked,
        error: const Value('额度不足'),
      ),
    );
    await pumpPage(tester);
    expect(find.text('暂无用量记录'), findsNothing);
    expect(find.text('已拦截'), findsOneWidget);
  });

  const zeroTotals = UsageTotals(
    todayInput: 0,
    todayOutput: 0,
    todayCost: 0,
    totalInput: 0,
    totalOutput: 0,
    totalCost: 0,
    outputByModule: {},
    outputByModel: {},
  );

  testWidgets('明细加载中不能提前显示空记录', (tester) async {
    final controller = StreamController<List<UsageLogEntry>>();
    addTearDown(controller.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usageTotalsProvider.overrideWith((_) async => zeroTotals),
          usageRecentProvider.overrideWith((_) => controller.stream),
        ],
        child: const MaterialApp(home: UsagePage()),
      ),
    );
    await tester.pump();
    expect(find.text('暂无用量记录'), findsNothing);
    controller.add([]);
    await tester.pumpAndSettle();
    expect(find.text('暂无用量记录'), findsOneWidget);
  });

  testWidgets('明细失败显示独立重试，重试后恢复真实空态', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usageTotalsProvider.overrideWith((_) async => zeroTotals),
          usageRecentProvider.overrideWith((_) {
            attempts++;
            return attempts == 1
                ? Stream<List<UsageLogEntry>>.error(StateError('读取失败'))
                : Stream.value(<UsageLogEntry>[]);
          }),
        ],
        child: const MaterialApp(home: UsagePage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('暂无用量记录'), findsNothing);
    for (
      var i = 0;
      i < 8 && find.text('重试明细').hitTestable().evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    expect(find.text('用量明细加载失败'), findsOneWidget);
    await tester.tap(find.text('重试明细').hitTestable());
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('暂无用量记录'), findsOneWidget);
  });

  testWidgets('320 窄屏可滚动查看汇总、图表与横向明细', (tester) async {
    await seedRows();
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(theme: AppTheme.light(), home: const UsagePage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.textContaining('最近明细'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final tableScroll = find.byWidgetPredicate(
      (widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal,
    );
    await tester.drag(tableScroll, const Offset(-1100, 0));
    await tester.pumpAndSettle();
    expect(find.text('已拦截').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
