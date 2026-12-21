import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../kb/providers/kb_providers.dart' show embeddingConfigProvider;
import '../../kb/services/kb_embedding_config.dart';
import '../providers/settings_providers.dart';
import 'settings_section.dart';

/// 向量化模型分组（docs/02 D7）：语义检索的嵌入模型选择；不选择时资料库
/// 检索自动降级为关键词（FTS）。候选 = 已配 Key 厂商下启用中且带
///「向量化」标签的模型（kb.embedding_model 设置，见 kb_embedding_config.dart）。
class EmbeddingSection extends ConsumerWidget {
  const EmbeddingSection({super.key});

  static bool _hasEmbeddingTag(String tagsJson) {
    try {
      final decoded = jsonDecode(tagsJson);
      if (decoded is List && decoded.contains('embedding')) return true;
    } on FormatException {
      // tags 损坏按无标签处理（与 _ModelTile 同容错）。
    }
    return false;
  }

  Future<void> _select(
    WidgetRef ref,
    int index,
    List<(ProviderRow, ModelRow)> candidates,
  ) async {
    final db = ref.read(settingsDbProvider);
    if (db == null) return;
    if (index < 0) {
      await KbEmbeddingConfigResolver.clear(db);
    } else {
      final (provider, model) = candidates[index];
      await KbEmbeddingConfigResolver.save(
        db,
        providerId: provider.id,
        model: model.modelId,
      );
    }
    // kb 模块 FutureProvider 有缓存，失效后检索页/详情页立即按新配置工作；
    // 本组件 watch embeddingConfigProvider，保存后勾选自动更新。
    ref.invalidate(embeddingConfigProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 直接 watch 厂商/模型流：拉取模型、改标签、启停、删厂商后无需重进页面。
    final providers =
        ref.watch(providersStreamProvider).value ?? const <ProviderRow>[];
    final candidates = <(ProviderRow, ModelRow)>[];
    for (final provider in providers) {
      if ((provider.keyRef ?? '').isEmpty) continue;
      final models =
          ref.watch(modelsByProviderProvider(provider.id)).value ??
          const <ModelRow>[];
      for (final model in models) {
        if (model.isActive && _hasEmbeddingTag(model.tags)) {
          candidates.add((provider, model));
        }
      }
    }
    final current = ref.watch(embeddingConfigProvider).value;
    var groupValue = -1;
    if (current != null) {
      for (var i = 0; i < candidates.length; i++) {
        final (provider, model) = candidates[i];
        if (provider.id == current.providerId &&
            model.modelId == current.model) {
          groupValue = i;
          break;
        }
      }
    }
    return SettingsSection(
      title: '向量化模型',
      subtitle: '用于资料库语义检索；不选择时自动降级为关键词检索',
      children: [
        if (candidates.isEmpty)
          const Text(
            '暂无可用的向量化模型：先在「厂商与模型」中添加 API Key 并拉取模型，'
            '标签为「向量化」的模型会出现在这里（通义/智谱等厂商提供）。',
          )
        else
          RadioGroup<int>(
            groupValue: groupValue,
            onChanged: (value) => _select(ref, value ?? -1, candidates),
            child: Column(
              children: [
                const RadioListTile<int>(
                  value: -1,
                  title: Text('不使用向量化'),
                  subtitle: Text('仅关键词检索'),
                  contentPadding: EdgeInsets.zero,
                ),
                for (var i = 0; i < candidates.length; i++)
                  RadioListTile<int>(
                    value: i,
                    title: Text(
                      '${candidates[i].$1.name} / ${candidates[i].$2.modelId}',
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
