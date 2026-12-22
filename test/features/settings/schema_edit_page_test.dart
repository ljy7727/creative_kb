// 资料模板表单：新建、校验、改名保留字段标识。
import 'package:creative_kb/features/kb/models/kb_schema.dart';
import 'package:creative_kb/features/settings/pages/schema_edit_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  KbSchema? saved;

  Future<void> open(WidgetTester tester, {KbSchema? schema}) async {
    saved = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await Navigator.of(context).push<KbSchema>(
                MaterialPageRoute(
                  builder: (_) => SchemaEditPage(schema: schema),
                ),
              );
            },
            child: const Text('打开'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('新建：名称必填，空字段行忽略，关键词按逗号拆分', (tester) async {
    await open(tester);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请填写模板名称'), findsOneWidget);

    await tester.enterText(field('模板名称'), '功法');
    await tester.enterText(field('关键词（用逗号隔开）'), '心法，剑诀');
    await tester.enterText(field('字段名称'), '品级');
    await tester.tap(find.text('添加字段'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(saved!.name, '功法');
    expect(saved!.matchKeywords, ['心法', '剑诀']);
    expect(saved!.fields.single.label, '品级');
    expect(saved!.id, isNotEmpty);
  });

  testWidgets('编辑：字段改名后标识不变，删除字段生效，重名被拦下', (tester) async {
    await open(
      tester,
      schema: const KbSchema(
        id: 'character',
        name: '人物',
        fields: [
          KbSchemaField(key: 'sect', label: '门派', required: true),
          KbSchemaField(key: 'level', label: '修为'),
        ],
      ),
    );
    await tester.enterText(field('字段名称').first, '修为');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.textContaining('重名'), findsOneWidget);

    await tester.enterText(field('字段名称').first, '所属势力');
    await tester.tap(find.byTooltip('删除字段').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final result = saved!.fields.single;
    expect(saved!.id, 'character');
    expect((result.key, result.label, result.required), ('sect', '所属势力', true));
    expect(tester.takeException(), isNull);
  });
}
