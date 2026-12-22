// 资料模板编辑：用表单维护模板名称、关键词和字段，不需要接触 JSON。
import 'package:flutter/material.dart';

import '../../../shared/dialogs.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/theme.dart';
import '../../kb/models/kb_schema.dart';
import '../../kb/widgets/kb_widgets.dart' show splitNames;

String schemaFieldTypeLabel(KbSchemaFieldType type) => switch (type) {
  KbSchemaFieldType.text => '短文本',
  KbSchemaFieldType.markdown => '长文本',
  KbSchemaFieldType.number => '数字',
  KbSchemaFieldType.enumeration => '选项',
};

class _FieldDraft {
  _FieldDraft([KbSchemaField? field])
    : key = field?.key ?? '',
      type = field?.type ?? KbSchemaFieldType.text,
      required = field?.required ?? false,
      label = TextEditingController(text: field?.label),
      options = TextEditingController(text: field?.options.join('，'));

  /// 已有字段保留原标识，改名后旧资料仍能对上。
  final String key;
  final TextEditingController label;
  final TextEditingController options;
  KbSchemaFieldType type;
  bool required;

  void dispose() {
    label.dispose();
    options.dispose();
  }
}

/// 保存时返回编辑好的模板，取消返回 null。
class SchemaEditPage extends StatefulWidget {
  const SchemaEditPage({super.key, this.schema});

  final KbSchema? schema;

  @override
  State<SchemaEditPage> createState() => _SchemaEditPageState();
}

class _SchemaEditPageState extends State<SchemaEditPage> {
  late final _name = TextEditingController(text: widget.schema?.name);
  late final _keywords = TextEditingController(
    text: widget.schema?.matchKeywords.join('，'),
  );
  late final _fields = [
    for (final field in widget.schema?.fields ?? const <KbSchemaField>[])
      _FieldDraft(field),
    if (widget.schema == null) _FieldDraft(),
  ];
  late final _id =
      widget.schema?.id ??
      'template_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
  late final _initial = _build().encode();
  String? _error;

  @override
  void initState() {
    super.initState();
    _initial; // 立即取快照，供离开时比较。
  }

  @override
  void dispose() {
    _name.dispose();
    _keywords.dispose();
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  KbSchema _build() {
    final used = {
      for (final field in _fields)
        if (field.key.isNotEmpty) field.key,
    };
    return KbSchema(
      id: _id,
      name: _name.text.trim(),
      matchKeywords: splitNames(_keywords.text),
      baseSchema: widget.schema?.baseSchema,
      fields: [
        for (final field in _fields)
          if (field.label.text.trim().isNotEmpty)
            KbSchemaField(
              key: field.key.isNotEmpty
                  ? field.key
                  : _newKey(field.label.text.trim(), used),
              label: field.label.text.trim(),
              type: field.type,
              required: field.required,
              options: field.type == KbSchemaFieldType.enumeration
                  ? splitNames(field.options.text)
                  : const [],
            ),
      ],
    );
  }

  /// 新字段直接用名称作标识；重名时加序号。
  static String _newKey(String label, Set<String> used) {
    var key = label;
    for (var i = 2; !used.add(key); i++) {
      key = '$label$i';
    }
    return key;
  }

  void _save() {
    final schema = _build();
    final labels = [for (final field in schema.fields) field.label];
    final emptyOptions = schema.fields
        .where(
          (f) => f.type == KbSchemaFieldType.enumeration && f.options.isEmpty,
        )
        .firstOrNull;
    final error = schema.name.isEmpty
        ? '请填写模板名称'
        : labels.toSet().length != labels.length
        ? '有重名的字段，请改成不同的名称'
        : emptyOptions != null
        ? '「${emptyOptions.label}」还没有填可选项'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(schema);
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedGuard(
      isDirty: () => _build().encode() != _initial,
      label: '资料模板',
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.schema == null ? '新建资料模板' : '编辑资料模板'),
          actionsPadding: AppTheme.actionPadding,
          actions: [FilledButton(onPressed: _save, child: const Text('保存'))],
        ),
        body: PageBody(
          children: [
            if (_error != null) ...[
              NoticeBar(_error!, kind: NoticeKind.error),
              const SizedBox(height: AppTheme.panelGap),
            ],
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: '模板名称',
                hintText: '例如：功法',
              ),
            ),
            const SizedBox(height: AppTheme.panelGap),
            TextField(
              controller: _keywords,
              decoration: const InputDecoration(
                labelText: '关键词（用逗号隔开）',
                helperText: '资料里出现这些词时，会自动建议使用这个模板',
              ),
            ),
            const SizedBox(height: AppTheme.gutter),
            PageSection(
              title: '字段',
              hint: '名称、标签、概述、正文和可信度每条资料都有，这里只加额外的。',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final field in _fields)
                    Padding(
                      key: ObjectKey(field),
                      padding: const EdgeInsets.only(bottom: AppTheme.panelGap),
                      child: _fieldRow(field),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _fields.add(_FieldDraft())),
                    icon: const Icon(Icons.add),
                    label: const Text('添加字段'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldRow(_FieldDraft field) {
    final name = TextField(
      controller: field.label,
      decoration: const InputDecoration(labelText: '字段名称'),
    );
    final type = DropdownButtonFormField<KbSchemaFieldType>(
      style: Theme.of(context).textTheme.bodyMedium,
      initialValue: field.type,
      isExpanded: true,
      decoration: const InputDecoration(labelText: '类型'),
      items: [
        for (final type in KbSchemaFieldType.values)
          DropdownMenuItem(
            value: type,
            child: Text(schemaFieldTypeLabel(type)),
          ),
      ],
      onChanged: (value) =>
          setState(() => field.type = value ?? KbSchemaFieldType.text),
    );
    final required = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(
          value: field.required,
          semanticLabel: '必填',
          onChanged: (value) => setState(() => field.required = value ?? false),
        ),
        const Text('必填'),
      ],
    );
    final remove = IconButton(
      tooltip: '删除字段',
      onPressed: () {
        setState(() => _fields.remove(field));
        // 等输入框从界面上移除后再释放控制器。
        WidgetsBinding.instance.addPostFrameCallback((_) => field.dispose());
      },
      icon: const Icon(Icons.delete_outline),
    );
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppTheme.controlGap,
        children: [
          if (constraints.maxWidth >= 520)
            Row(
              spacing: AppTheme.controlGap,
              children: [
                Expanded(child: name),
                SizedBox(width: 130, child: type),
                required,
                remove,
              ],
            )
          else ...[
            name,
            Row(
              spacing: AppTheme.smallGap,
              children: [
                Expanded(child: type),
                required,
                remove,
              ],
            ),
          ],
          if (field.type == KbSchemaFieldType.enumeration)
            TextField(
              controller: field.options,
              decoration: const InputDecoration(
                labelText: '可选项（用逗号隔开）',
                hintText: '例如：正道，魔道，中立',
              ),
            ),
        ],
      ),
    );
  }
}
