import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/tasks/cost_estimator.dart';
import 'package:creative_kb/features/settings/providers/settings_providers.dart';
import 'package:creative_kb/features/settings/widgets/model_prices_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('模型单价表单校验、保存、修改和恢复默认', (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsDbProvider.overrideWithValue(db)],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ModelPricesSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加模型单价'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请填写模型 ID'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'custom-model');
    await tester.enterText(fields.at(1), '-1');
    await tester.enterText(fields.at(2), '20');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请输入大于或等于 0 的有限数字'), findsOneWidget);
    await tester.enterText(fields.at(1), '5');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect((await CostEstimator(db).load()).single.inputPerMillion, 5);
    expect(find.text('custom-model'), findsOneWidget);
    await tester.tap(find.text('custom-model'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '10');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect((await CostEstimator(db).load()).single.inputPerMillion, 10);
    await tester.tap(find.byTooltip('恢复默认单价'));
    await tester.pumpAndSettle();
    expect(await CostEstimator(db).load(), isEmpty);
    expect(find.text('custom-model'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
