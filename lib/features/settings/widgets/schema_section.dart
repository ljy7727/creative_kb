import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/dialogs.dart';
import '../../../shared/theme.dart';
import '../../kb/models/kb_schema.dart';
import '../../kb/providers/kb_providers.dart'
    show schemaDirProvider, schemaRegistryProvider;
import '../../kb/services/schema_registry.dart';
import '../pages/schema_edit_page.dart';
import 'settings_section.dart';

class SchemaSection extends ConsumerWidget {
  const SchemaSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schemasAsync = ref.watch(schemaRegistryProvider);
    return SettingsSection(
      title: '资料模板',
      subtitle: '决定不同类型的资料有哪些额外字段，例如人物的门派、修为。',
      children: [
        schemasAsync.when(
          skipLoadingOnReload: true,
          loading: () => const Text('读取中…'),
          error: (error, _) => Text('读取失败：$error'),
          data: (schemas) => Column(
            children: [
              for (final schema in schemas)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(schema.name),
                  subtitle: Text(
                    schema.fields.isEmpty
                        ? '没有额外字段'
                        : schema.fields.map((f) => f.label).join('、'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _edit(context, ref, schema),
                  trailing: IconButton(
                    tooltip: '删除模板',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, schema),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.controlGap),
        Wrap(
          spacing: AppTheme.controlGap,
          runSpacing: AppTheme.controlGap,
          children: [
            OutlinedButton.icon(
              onPressed: () => _edit(context, ref, null),
              icon: const Icon(Icons.add),
              label: const Text('新建模板'),
            ),
            TextButton(
              onPressed: () => _run(context, ref, (registry) async {
                final written = await registry.restoreBuiltin();
                return written.isEmpty
                    ? '内置模板都在，没有需要恢复的'
                    : '已恢复 ${written.length} 个内置模板';
              }),
              child: const Text('恢复内置模板'),
            ),
          ],
        ),
      ],
    );
  }

  /// 执行一次模板文件操作，刷新列表并提示结果。
  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<String> Function(SchemaRegistry registry) action,
  ) async {
    String message;
    try {
      final Directory? dir = await ref.read(schemaDirProvider.future);
      if (dir == null) {
        message = '数据目录不可用';
      } else {
        message = await action(SchemaRegistry(dir));
        ref.invalidate(schemaRegistryProvider);
      }
    } catch (error) {
      message = '操作失败：$error';
    }
    if (context.mounted) showToast(context, message);
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    KbSchema? existing,
  ) async {
    final schema = await Navigator.of(context).push<KbSchema>(
      MaterialPageRoute(builder: (_) => SchemaEditPage(schema: existing)),
    );
    if (schema == null || !context.mounted) return;
    await _run(context, ref, (registry) async {
      await registry.save(schema);
      return '模板已保存';
    });
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    KbSchema schema,
  ) async {
    final confirmed = await confirmDanger(
      context,
      title: '删除模板「${schema.name}」？',
      message: '只删除模板，已经入库的资料不受影响。',
    );
    if (!confirmed || !context.mounted) return;
    await _run(context, ref, (registry) async {
      await registry.delete(schema.id);
      return '已删除模板';
    });
  }
}
