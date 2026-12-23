import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/llm/providers.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/theme.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

/// DeepSeek 接入（docs/02 A2/A3）：填 Key 后自动获取模型，再选用哪个模型。
class DeepSeekSection extends ConsumerStatefulWidget {
  const DeepSeekSection({super.key});

  @override
  ConsumerState<DeepSeekSection> createState() => _DeepSeekSectionState();
}

class _DeepSeekSectionState extends ConsumerState<DeepSeekSection> {
  final _keyController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  AppDatabase get _db => ref.read(settingsDbProvider)!;

  Future<void> _run(Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    String message;
    try {
      message = await action();
    } catch (e) {
      message = '操作失败：$e';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, message);
  }

  Future<void> _saveKey(ProviderRow? provider) async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      showToast(context, '请先输入 API Key');
      return;
    }
    await _run(() async {
      final others = [
        for (final row in await _db.providersDao.getAll())
          if (row.id != provider?.id && row.keyRef != null) row.keyRef!,
      ];
      // 沿用自己的引用名；与其他厂商撞名（旧版本遗留）时换一个新的。
      final current = provider?.keyRef ?? '';
      final keyRef = current.isNotEmpty && !others.contains(current)
          ? current
          : buildKeyRef(
              presetCode: DeepSeekProvider.code,
              providerName: 'main',
              taken: others,
            );
      await ref.read(secureKeysProvider).save(keyRef, key);
      if (provider == null) {
        await _db.providersDao.add(
          ProvidersCompanion.insert(
            name: DeepSeekProvider.displayName,
            baseUrl: DeepSeekProvider.baseUrl,
            presetCode: DeepSeekProvider.code,
            keyRef: Value(keyRef),
          ),
        );
      } else if (provider.keyRef != keyRef) {
        await _db.providersDao.updateRow(
          provider.copyWith(keyRef: Value(keyRef)),
        );
      }
      _keyController.clear();
      final saved = (await _db.providersDao.getAll()).firstWhere(
        (row) => row.keyRef == keyRef,
      );
      try {
        await _fetchModels(saved, key);
      } catch (e) {
        return 'API Key 已保存，但没连上 DeepSeek：$e';
      }
      return '已连接 DeepSeek，可以使用 AI 功能了';
    });
  }

  Future<void> _refreshModels(ProviderRow provider) => _run(() async {
    final key = await ref.read(secureKeysProvider).read(provider.keyRef!);
    if (key == null || key.isEmpty) return '没有找到已保存的 API Key，请重新填写';
    final count = await _fetchModels(provider, key);
    return '已获取 $count 个模型';
  });

  Future<int> _fetchModels(ProviderRow provider, String key) async {
    final fetched = await ref
        .read(modelCatalogProvider)
        .refresh(
          provider: ProviderConfig(
            name: provider.name,
            baseUrl: provider.baseUrl,
            apiKey: key,
          ),
          providerId: provider.id,
        );
    final models = await _db.modelsDao.byProvider(provider.id);
    final active = models.where((model) => model.isActive).firstOrNull;
    final chosen = active ?? models.firstOrNull;
    if (chosen != null) {
      await _db.modelsDao.activateOnly(provider.id, chosen.id);
    }
    return fetched.length;
  }

  Future<void> _remove(ProviderRow provider, {required String title}) async {
    final confirmed = await confirmDanger(
      context,
      title: title,
      message: '保存在这台设备上的 API Key 会删除。以后要用可以重新填写。',
    );
    if (!confirmed) return;
    await _run(() async {
      final keyRef = provider.keyRef ?? '';
      // 旧版本可能让两个厂商共用引用名：仍有人用时不删 Key。
      final shared = (await _db.providersDao.getAll()).any(
        (row) => row.id != provider.id && row.keyRef == keyRef,
      );
      if (keyRef.isNotEmpty && !shared) {
        await ref.read(secureKeysProvider).delete(keyRef);
      }
      await _db.transaction(() async {
        await _db.modelsDao.removeByProvider(provider.id);
        await _db.providersDao.remove(provider.id);
      });
      return '已删除';
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    _keyController
      ..text = text
      ..selection = TextSelection.collapsed(offset: text.length);
  }

  @override
  Widget build(BuildContext context) {
    final rows =
        ref.watch(providersStreamProvider).value ?? const <ProviderRow>[];
    final provider = rows
        .where((row) => row.presetCode == DeepSeekProvider.code)
        .firstOrNull;
    final hasKey = (provider?.keyRef ?? '').isNotEmpty;
    final others = [
      for (final row in rows)
        if (row.id != provider?.id) row,
    ];
    return SettingsSection(
      title: 'DeepSeek',
      subtitle:
          'AI 功能都通过 DeepSeek 完成。API Key（接口密钥）在 platform.deepseek.com '
          '创建，只存在这台设备的系统安全存储里，不会进数据库和备份。',
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final field = TextField(
              controller: _keyController,
              // 不用 password 模式：Android 安全键盘会禁用复制粘贴，
              // API Key 很长，必须支持从剪贴板粘贴。
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: hasKey ? '更换 API Key' : 'API Key',
                helperText: hasKey ? '已保存，不更换就不用填' : null,
                suffixIcon: IconButton(
                  tooltip: '从剪贴板粘贴',
                  icon: const Icon(Icons.content_paste),
                  onPressed: _paste,
                ),
              ),
            );
            final save = FilledButton(
              onPressed: _busy ? null : () => _saveKey(provider),
              child: Text(_busy ? '请稍候…' : '保存并连接'),
            );
            if (constraints.maxWidth < 420) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppTheme.controlGap,
                children: [field, save],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppTheme.controlGap,
              children: [
                Expanded(child: field),
                save,
              ],
            );
          },
        ),
        if (provider != null && hasKey) ...[
          const SizedBox(height: AppTheme.panelGap),
          _ModelPicker(providerId: provider.id),
          const SizedBox(height: AppTheme.controlGap),
          Wrap(
            spacing: AppTheme.controlGap,
            runSpacing: AppTheme.smallGap,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _refreshModels(provider),
                icon: const Icon(Icons.refresh),
                label: const Text('刷新模型列表'),
              ),
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => _remove(provider, title: '删除 DeepSeek 的 API Key？'),
                icon: const Icon(Icons.delete_outline),
                label: const Text('删除 Key'),
              ),
            ],
          ),
        ],
        // 旧版本添加的其他厂商不再使用，留着入口让用户清掉 Key。
        if (others.isNotEmpty) ...[
          const Divider(height: AppTheme.sectionGap),
          const Text('以前添加的其他服务商，现在不再用于 AI 整理和生成，可以删除：'),
          for (final row in others)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(row.name),
              trailing: IconButton(
                tooltip: '删除',
                icon: const Icon(Icons.delete_outline),
                onPressed: _busy
                    ? null
                    : () => _remove(row, title: '删除「${row.name}」？'),
              ),
            ),
        ],
      ],
    );
  }
}

/// 选用哪个模型：选中的启用，其余停用；各 AI 功能取第一个启用的模型。
class _ModelPicker extends ConsumerWidget {
  const _ModelPicker({required this.providerId});

  final int providerId;

  static String? _describe(String modelId) {
    if (modelId.startsWith('deepseek-flash')) return '速度快、价格低，能识别图片文字';
    if (modelId.startsWith('deepseek-v4-pro')) return '价格约为 flash 的 3 到 5 倍';
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final models =
        ref.watch(modelsByProviderProvider(providerId)).value ??
        const <ModelRow>[];
    if (models.isEmpty) {
      return const Text('还没有模型列表，点「刷新模型列表」获取。');
    }
    final current = models.where((model) => model.isActive).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('使用的模型', style: Theme.of(context).textTheme.titleSmall),
        RadioGroup<int>(
          groupValue: current?.id,
          onChanged: (id) {
            if (id == null) return;
            ref
                .read(settingsDbProvider)!
                .modelsDao
                .activateOnly(providerId, id);
          },
          child: Column(
            children: [
              for (final model in models)
                RadioListTile<int>(
                  contentPadding: EdgeInsets.zero,
                  value: model.id,
                  title: Text(model.displayName),
                  subtitle: switch (_describe(model.modelId)) {
                    final text? => Text(text),
                    null => null,
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
