import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/llm/json_extract.dart';
import '../../../core/llm/providers.dart';
import '../../../shared/dialogs.dart';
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
      title: '模型厂商',
      subtitle: 'AI 功能要用到的服务商和密钥（API Key）。密钥只存在这台设备的系统安全存储里，不会进数据库和备份。',
      children: [
        if (providers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTheme.controlGap),
            child: Text('还没有厂商。添加一个并填好 API Key，就能使用 AI 功能。'),
          ),
        for (final provider in providers)
          _ProviderTile(key: ValueKey(provider.id), provider: provider),
        const SizedBox(height: AppTheme.controlGap),
        OutlinedButton.icon(
          onPressed: () => _showAddProviderDialog(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('添加厂商'),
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
      showToast(context, '请先输入 API Key');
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
      if (mounted) showToast(context, 'API Key 已保存');
    } catch (e) {
      if (mounted) showToast(context, '保存失败：$e');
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
        showToast(context, '请先保存该厂商的 API Key');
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
      if (mounted) showToast(context, '已获取 ${count.length} 个模型');
    } catch (e) {
      if (mounted) showToast(context, '拉取失败：$e');
    } finally {
      if (mounted) setState(() => _pulling = false);
    }
  }

  Future<void> _deleteProvider() async {
    final confirmed = await confirmDanger(
      context,
      title: '删除厂商「${_provider.name}」？',
      message: '它的模型列表和已保存的 API Key 会一起删除。',
    );
    if (!confirmed) return;
    final db = ref.read(settingsDbProvider)!;
    final keyRef = _provider.keyRef;
    final shared =
        keyRef != null &&
        (await db.providersDao.getAll()).any(
          (row) => row.id != _provider.id && row.keyRef == keyRef,
        );
    // 旧版本可能让两个厂商共用引用名：仍有人用时不删 Key。
    if (keyRef != null && keyRef.isNotEmpty && !shared) {
      await ref.read(secureKeysProvider).delete(keyRef);
    }
    await db.transaction(() async {
      await db.modelsDao.removeByProvider(_provider.id);
      await db.providersDao.remove(_provider.id);
    });
    if (mounted) showToast(context, '已删除厂商');
  }

  @override
  Widget build(BuildContext context) {
    final modelsAsync = ref.watch(modelsByProviderProvider(_provider.id));
    final models = modelsAsync.value ?? const <ModelRow>[];
    final hasKey = _provider.keyRef != null && _provider.keyRef!.isNotEmpty;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      title: Text(_provider.name),
      subtitle: Text(
        hasKey ? '${models.length} 个模型 · ${_provider.baseUrl}' : '还没有填 API Key',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.controlGap),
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
                    label: const Text('获取模型列表'),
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
                  child: Text('还没有模型。保存 Key 后点「获取模型列表」。'),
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
    'embedding': '语义检索',
    'vision': '识图',
  };

  ModelRow get _model => widget.model;

  List<String> get _tags => decodeStringList(_model.tags);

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
          title: const Text('模型用途'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('根据模型名称自动识别，不对可以改。'),
              for (final entry in _allTags.entries)
                CheckboxListTile(
                  dense: true,
                  title: Text(entry.value),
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
    final tags = _tags;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        _model.displayName,
        style: _model.isActive
            ? null
            : TextStyle(color: AppTheme.tertiaryTextColor(context)),
      ),
      subtitle: tags.isEmpty
          ? null
          : Text(tags.map((tag) => _allTags[tag] ?? tag).join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '修改用途',
            onPressed: _editTags,
            icon: const Icon(Icons.sell_outlined, size: 18),
          ),
          Tooltip(
            message: _model.isActive ? '已启用' : '已停用',
            child: Switch(value: _model.isActive, onChanged: _toggleActive),
          ),
        ],
      ),
    );
  }
}

typedef _NewProvider = ({
  ProviderPreset preset,
  String name,
  String baseUrl,
  String key,
});

class _AddProviderDialog extends StatefulWidget {
  const _AddProviderDialog();

  @override
  State<_AddProviderDialog> createState() => _AddProviderDialogState();
}

class _AddProviderDialogState extends State<_AddProviderDialog> {
  final _form = GlobalKey<FormState>();
  var _preset = ProviderPreset.deepseek;
  late final _name = TextEditingController(text: _preset.displayName);
  late final _baseUrl = TextEditingController(text: _preset.baseUrl);
  final _key = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _key.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop((
      preset: _preset,
      name: _name.text.trim(),
      baseUrl: _baseUrl.text.trim(),
      key: _key.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('添加厂商'),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppTheme.panelGap,
          children: [
            DropdownButtonFormField<ProviderPreset>(
              style: Theme.of(context).textTheme.bodyMedium,
              isExpanded: true,
              initialValue: _preset,
              decoration: const InputDecoration(labelText: '厂商'),
              items: [
                for (final preset in ProviderPreset.values)
                  DropdownMenuItem(
                    value: preset,
                    child: Text(
                      preset.displayName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                _preset = value ?? ProviderPreset.custom;
                _name.text = _preset.displayName;
                _baseUrl.text = _preset.baseUrl;
              },
            ),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: '显示名称'),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? '请填写名称' : null,
            ),
            TextFormField(
              controller: _baseUrl,
              decoration: const InputDecoration(
                labelText: '接口地址',
                helperText: '选好厂商会自动填写，一般不用改',
              ),
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? '请填写接口地址'
                  : validateProviderBaseUrl(value!.trim()),
            ),
            TextFormField(
              controller: _key,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'API Key（可以稍后再填）',
                suffixIcon: IconButton(
                  tooltip: '从剪贴板粘贴',
                  icon: const Icon(Icons.content_paste),
                  onPressed: () => _pasteKey(_key),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: _submit, child: const Text('添加')),
    ],
  );
}

Future<void> _showAddProviderDialog(BuildContext context, WidgetRef ref) async {
  final added = await showDialog<_NewProvider>(
    context: context,
    builder: (_) => const _AddProviderDialog(),
  );
  if (added == null || !context.mounted) return;
  final (:preset, :name, :baseUrl, :key) = added;
  final db = ref.read(settingsDbProvider)!;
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
  if (context.mounted) showToast(context, '已添加厂商，展开后点「获取模型列表」');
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
