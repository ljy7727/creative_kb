import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kb/models/kb_schema.dart';
import '../../kb/providers/kb_providers.dart'
    show schemaDirProvider, schemaRegistryProvider;
import '../../kb/services/schema_registry.dart';
import 'settings_section.dart';

class SchemaSection extends ConsumerWidget {
  const SchemaSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schemasAsync = ref.watch(schemaRegistryProvider);
    return SettingsSection(
      title: 'Schema 注册表',
      subtitle: '入库向导的扩展字段模板，JSON 文件存于应用数据目录 schemas/，保存即热加载。',
      children: [
        schemasAsync.when(
          loading: () =>
              const Padding(padding: EdgeInsets.all(8), child: Text('读取中…')),
          error: (error, _) => Text('读取失败：$error'),
          data: (schemas) => Column(
            children: [
              for (final schema in schemas)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${schema.name}（${schema.id}）'),
                  subtitle: Text(
                    schema.fields.isEmpty
                        ? '无扩展字段'
                        : schema.fields.map((f) => f.label).join('、'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '编辑 JSON',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            _showSchemaJsonDialog(context, ref, schema),
                      ),
                      IconButton(
                        tooltip: '删除',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteSchema(context, ref, schema),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _showSchemaJsonDialog(context, ref, null),
              icon: const Icon(Icons.add),
              label: const Text('新增 Schema'),
            ),
            OutlinedButton.icon(
              onPressed: () => _restoreBuiltin(context, ref),
              icon: const Icon(Icons.restore),
              label: const Text('恢复内置 4 套'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showSchemaJsonDialog(
    BuildContext context,
    WidgetRef ref,
    KbSchema? existing,
  ) async {
    final controller = TextEditingController(
      text:
          existing?.encode() ??
          const JsonEncoder.withIndent('  ').convert({
            'id': 'my_schema',
            'name': '我的模板',
            'matchKeywords': ['关键词'],
            'baseSchema': 'general',
            'fields': [
              {
                'key': 'field1',
                'label': '字段1',
                'type': 'text',
                'required': false,
              },
            ],
          }),
    );
    final errorNotifier = ValueNotifier<String?>(null);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(
          existing == null ? '新增 Schema' : '编辑 Schema：${existing.id}',
        ),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<String?>(
                valueListenable: errorNotifier,
                builder: (_, error, _) => error == null
                    ? const SizedBox.shrink()
                    : Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: controller,
                maxLines: 14,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Schema JSON',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              try {
                final decoded = jsonDecode(controller.text);
                if (decoded is! Map<String, dynamic>) {
                  errorNotifier.value = '顶层必须是 JSON 对象';
                  return;
                }
                final schema = KbSchema.fromJson(decoded);
                if (schema.id.trim().isEmpty) {
                  errorNotifier.value = 'id 不能为空';
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              } on FormatException catch (e) {
                errorNotifier.value = 'JSON 不合法：${e.message}';
              } catch (e) {
                errorNotifier.value = '$e';
              }
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    errorNotifier.dispose();
    if (confirmed != true) return;
    try {
      final schema = KbSchema.fromJson(
        jsonDecode(controller.text) as Map<String, dynamic>,
      );
      final dir = await ref.read(schemaDirProvider.future);
      if (dir == null) {
        if (context.mounted) showSettingsToast(context, '数据目录不可用，无法保存');
        return;
      }
      await SchemaRegistry(dir).save(schema);
      ref.invalidate(schemaRegistryProvider);
      if (context.mounted) showSettingsToast(context, 'Schema 已保存并热加载');
    } catch (e) {
      if (context.mounted) showSettingsToast(context, '保存失败：$e');
    }
  }

  Future<void> _deleteSchema(
    BuildContext context,
    WidgetRef ref,
    KbSchema schema,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除 Schema「${schema.name}」？'),
        content: const Text('仅删除模板文件，不影响已入库条目。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final dir = await ref.read(schemaDirProvider.future);
    if (dir == null) return;
    await SchemaRegistry(dir).delete(schema.id);
    ref.invalidate(schemaRegistryProvider);
    if (context.mounted) showSettingsToast(context, '已删除');
  }

  Future<void> _restoreBuiltin(BuildContext context, WidgetRef ref) async {
    final dir = await ref.read(schemaDirProvider.future);
    if (dir == null) {
      if (context.mounted) showSettingsToast(context, '数据目录不可用');
      return;
    }
    final written = await SchemaRegistry(dir).restoreBuiltin();
    ref.invalidate(schemaRegistryProvider);
    if (context.mounted) {
      showSettingsToast(context, '已补写 ${written.length} 个内置 Schema（不覆盖已有）');
    }
  }
}
