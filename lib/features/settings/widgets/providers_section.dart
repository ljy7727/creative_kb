import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/llm/llm_client.dart' show LlmException;
import '../../../core/llm/providers.dart';
import '../../../shared/theme.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

class ProvidersSection extends ConsumerWidget {
  const ProvidersSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providers =
        ref.watch(providersStreamProvider).value ?? const <ProviderRow>[];
    return SettingsSection(
      title: '厂商与 API Key',
      subtitle:
          'Key 只写入系统安全存储（Windows 凭据管理器 / Android Keystore），'
          '数据库仅保存引用名。模型标签为自动识别，可手动修正。',
      children: [
        if (providers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTheme.controlGap),
            child: Text('尚未配置厂商。添加一个厂商并填入 API Key 后即可使用 AI 功能。'),
          ),
        for (final provider in providers)
          _ProviderTile(key: ValueKey(provider.id), provider: provider),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonalIcon(
            onPressed: () => _showAddProviderDialog(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('添加厂商'),
          ),
        ),
      ],
    );
  }
}

class _ProviderTile extends ConsumerStatefulWidget {
  const _ProviderTile({super.key, required this.provider});

  final ProviderRow provider;

  @override
  ConsumerState<_ProviderTile> createState() => _ProviderTileState();
}

class _ProviderTileState extends ConsumerState<_ProviderTile> {
  final _keyController = TextEditingController();
  bool _savingKey = false;
  bool _pulling = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  ProviderRow get _provider => widget.provider;

  Future<void> _saveKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      showSettingsToast(context, '请先输入 API Key');
      return;
    }
    setState(() => _savingKey = true);
    try {
      final db = ref.read(settingsDbProvider)!;
      final others = [
        for (final row in await db.providersDao.getAll())
          if (row.id != _provider.id && row.keyRef != null) row.keyRef!,
      ];
      // 沿用自己的引用名；与其他厂商撞名（旧版本遗留）时换一个新的。
      final current = _provider.keyRef;
      final keyRef =
          current != null && current.isNotEmpty && !others.contains(current)
          ? current
          : buildKeyRef(
              presetCode: _provider.presetCode,
              providerName: _provider.name,
              taken: others,
            );
      await ref.read(secureKeysProvider).save(keyRef, key);
      if (_provider.keyRef != keyRef) {
        await ref
            .read(settingsDbProvider)!
            .providersDao
            .updateRow(_provider.copyWith(keyRef: Value<String?>(keyRef)));
      }
      _keyController.clear();
      if (mounted) showSettingsToast(context, 'Key 已保存到安全存储');
    } catch (e) {
      if (mounted) showSettingsToast(context, '保存失败：$e');
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  Future<void> _pullModels() async {
    if (_pulling) return;
    setState(() => _pulling = true);
    try {
      final keyRef = _provider.keyRef;
      final apiKey = keyRef == null
          ? null
          : await ref.read(secureKeysProvider).read(keyRef);
      if (apiKey == null || apiKey.isEmpty) {
        if (!mounted) return;
        showSettingsToast(context, '请先保存该厂商的 API Key');
        return;
      }
      final count = await ref
          .read(modelCatalogProvider)
          .refresh(
            provider: ProviderConfig(
              name: _provider.name,
              baseUrl: _provider.baseUrl,
              apiKey: apiKey,
            ),
            providerId: _provider.id,
          );
      if (mounted) showSettingsToast(context, '已拉取 ${count.length} 个模型并自动打标签');
    } catch (e) {
      if (mounted) {
        // 类型化 LLM 异常展示中文 message，不再暴露 LlmXxxException 类名。
        final detail = e is LlmException ? e.message : '$e';
        showSettingsToast(context, '拉取失败：$detail');
      }
    } finally {
      if (mounted) setState(() => _pulling = false);
    }
  }

  Future<void> _deleteProvider() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除厂商？'),
        content: Text('将同时删除 ${_provider.name} 的模型列表与已存 Key。'),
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
    final db = ref.read(settingsDbProvider)!;
    await db.modelsDao.removeByProvider(_provider.id);
    final keyRef = _provider.keyRef;
    final shared =
        keyRef != null &&
        (await ref.read(settingsDbProvider)!.providersDao.getAll()).any(
          (row) => row.id != _provider.id && row.keyRef == keyRef,
        );
    // 旧版本可能让两个厂商共用引用名：仍有人用时不删 Key。
    if (keyRef != null && keyRef.isNotEmpty && !shared) {
      await ref.read(secureKeysProvider).delete(keyRef);
    }
    await db.providersDao.remove(_provider.id);
    if (mounted) showSettingsToast(context, '已删除厂商');
  }

  @override
  Widget build(BuildContext context) {
    final modelsAsync = ref.watch(modelsByProviderProvider(_provider.id));
    final models = modelsAsync.value ?? const <ModelRow>[];
    final hasKey = _provider.keyRef != null && _provider.keyRef!.isNotEmpty;
    return ExpansionTile(
      title: Text(_provider.name),
      subtitle: Text(
        '${_provider.baseUrl}\n'
        '${hasKey ? '已配置 Key' : '未配置 Key'} · ${models.length} 个模型',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.sectionGap,
            0,
            AppTheme.sectionGap,
            AppTheme.panelGap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final field = TextField(
                    controller: _keyController,
                    // 不用 password 模式：Android 安全键盘会禁用复制粘贴，
                    // API Key 很长，必须支持从剪贴板粘贴。
                    obscureText: false,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: '从剪贴板粘贴',
                        icon: const Icon(Icons.content_paste),
                        onPressed: () => _pasteKey(_keyController),
                      ),
                    ),
                  );
                  final save = FilledButton(
                    onPressed: _savingKey ? null : _saveKey,
                    child: const Text('保存 Key'),
                  );
                  if (constraints.maxWidth < 360) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppTheme.controlGap,
                      children: [field, save],
                    );
                  }
                  return Row(
                    spacing: AppTheme.controlGap,
                    children: [
                      Expanded(child: field),
                      save,
                    ],
                  );
                },
              ),
              const SizedBox(height: AppTheme.controlGap),
              Wrap(
                spacing: AppTheme.controlGap,
                runSpacing: AppTheme.smallGap,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pulling ? null : _pullModels,
                    icon: _pulling
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_download_outlined),
                    label: const Text('拉取模型'),
                  ),
                  TextButton.icon(
                    onPressed: _deleteProvider,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('删除厂商'),
                  ),
                ],
              ),
              const Divider(),
              if (models.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppTheme.controlGap),
                  child: Text('尚未拉取模型。保存 Key 后点「拉取模型」。'),
                )
              else
                for (final model in models)
                  _ModelTile(key: ValueKey(model.id), model: model),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModelTile extends ConsumerStatefulWidget {
  const _ModelTile({super.key, required this.model});

  final ModelRow model;

  @override
  ConsumerState<_ModelTile> createState() => _ModelTileState();
}

class _ModelTileState extends ConsumerState<_ModelTile> {
  static const _allTags = <String, String>{
    'general': '通用',
    'reasoning': '推理',
    'long_context': '长上下文',
    'embedding': '向量化',
    'vision': '视觉',
  };

  ModelRow get _model => widget.model;

  List<String> get _tags {
    try {
      final decoded = jsonDecode(_model.tags);
      if (decoded is List) return [for (final t in decoded) '$t'];
    } on FormatException {
      // tags 损坏按空处理。
    }
    return const [];
  }

  Future<void> _toggleActive(bool value) async {
    await ref.read(settingsDbProvider)!.modelsDao.setActive(_model.id, value);
  }

  Future<void> _editTags() async {
    final selected = {..._tags};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('模型标签'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('自动识别，可手动修正'),
              for (final entry in _allTags.entries)
                CheckboxListTile(
                  dense: true,
                  title: Text(entry.value),
                  subtitle: Text(entry.key),
                  value: selected.contains(entry.key),
                  onChanged: (checked) => setDialogState(() {
                    if (checked == true) {
                      selected.add(entry.key);
                    } else {
                      selected.remove(entry.key);
                    }
                  }),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await ref
          .read(settingsDbProvider)!
          .modelsDao
          .updateTags(_model.id, jsonEncode(selected.toList()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _editTags,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTheme.smallGap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _model.displayName,
                    style: TextStyle(
                      decoration: _model.isActive
                          ? null
                          : TextDecoration.lineThrough,
                    ),
                  ),
                  Wrap(
                    spacing: AppTheme.smallGap,
                    children: [
                      for (final tag in _tags)
                        Chip(
                          label: Text(
                            _allTags[tag] ?? tag,
                            style: const TextStyle(fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Switch(value: _model.isActive, onChanged: _toggleActive),
      ],
    );
  }
}

Future<void> _showAddProviderDialog(BuildContext context, WidgetRef ref) async {
  var preset = ProviderPreset.deepseek;
  final nameController = TextEditingController(text: preset.displayName);
  final baseUrlController = TextEditingController(text: preset.baseUrl);
  final keyController = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        scrollable: true,
        title: const Text('添加厂商'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<ProviderPreset>(
              isExpanded: true,
              initialValue: preset,
              decoration: const InputDecoration(labelText: '预设'),
              items: [
                for (final p in ProviderPreset.values)
                  DropdownMenuItem(
                    value: p,
                    child: Text(p.displayName, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setDialogState(() {
                preset = value ?? ProviderPreset.custom;
                nameController.text = preset.displayName;
                baseUrlController.text = preset.baseUrl;
              }),
            ),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: '名称'),
            ),
            TextField(
              controller: baseUrlController,
              decoration: const InputDecoration(
                labelText: 'Base URL（OpenAI 兼容根路径）',
              ),
            ),
            TextField(
              controller: keyController,
              obscureText: false,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'API Key（可稍后在列表中填写）',
                suffixIcon: IconButton(
                  tooltip: '从剪贴板粘贴',
                  icon: const Icon(Icons.content_paste),
                  onPressed: () => _pasteKey(keyController),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('添加'),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) return;
  if (!context.mounted) return;
  final name = nameController.text.trim();
  final baseUrl = baseUrlController.text.trim();
  if (name.isEmpty || baseUrl.isEmpty) {
    showSettingsToast(context, '名称与 Base URL 不能为空');
    return;
  }
  final urlIssue = validateProviderBaseUrl(baseUrl);
  if (urlIssue != null) {
    showSettingsToast(context, urlIssue);
    return;
  }
  final db = ref.read(settingsDbProvider)!;
  final key = keyController.text.trim();
  // 没填 Key 就不写引用名，避免列表误判为「已配置」。
  final keyRef = key.isEmpty
      ? null
      : buildKeyRef(
          presetCode: preset.name,
          providerName: name,
          taken: [
            for (final row in await db.providersDao.getAll())
              if (row.keyRef != null) row.keyRef!,
          ],
        );
  await db.providersDao.add(
    ProvidersCompanion.insert(
      name: name,
      baseUrl: baseUrl,
      presetCode: preset.name,
      keyRef: Value<String?>(keyRef),
    ),
  );
  if (keyRef != null) {
    await ref.read(secureKeysProvider).save(keyRef, key);
  }
  if (context.mounted) showSettingsToast(context, '已添加厂商，可点「拉取模型」获取模型列表');
}

/// 从剪贴板粘贴到 API Key 输入框（安全键盘禁用复制时的替代入口）。
Future<void> _pasteKey(TextEditingController controller) async {
  final data = await Clipboard.getData(Clipboard.kTextPlain);
  final text = data?.text?.trim();
  if (text == null || text.isEmpty) return;
  controller
    ..text = text
    ..selection = TextSelection.collapsed(offset: text.length);
}
