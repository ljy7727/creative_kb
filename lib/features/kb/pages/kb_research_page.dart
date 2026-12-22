// 资料库「AI 搜集」页：输入主题 → DeepSeek 联网搜索/抓取 → 结构化 → 转入库预览。
// 需要已配置 DeepSeek 厂商（/v1/tools/search、/v1/tools/fetch 仅 DeepSeek 提供）。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/intensity_picker.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/theme.dart';
import '../providers/kb_providers.dart';
import '../services/kb_research_service.dart';
import 'kb_ingest_wizard_page.dart';

class KbResearchPage extends ConsumerStatefulWidget {
  const KbResearchPage({super.key});

  @override
  ConsumerState<KbResearchPage> createState() => _KbResearchPageState();
}

class _KbResearchPageState extends ConsumerState<KbResearchPage> {
  final _topicController = TextEditingController();
  String? _intensityCode;
  bool _fetchPages = false;
  bool _running = false;
  bool _cancelRequested = false;
  String _stage = '';
  String? _error;
  KbResearchOutcome? _outcome;

  @override
  void dispose() {
    // 离开页面即停止后台搜集，避免继续消耗额度。
    _cancelRequested = true;
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_running) return;
    setState(() {
      _running = true;
      _cancelRequested = false;
      _error = null;
      _outcome = null;
      _stage = '准备中…';
    });
    try {
      final service = ref.read(kbResearchServiceProvider);
      final outcome = await service.run(
        topic: _topicController.text,
        intensity: ref.readIntensityParams(_intensityCode),
        fetchPages: _fetchPages,
        isCancelled: () => _cancelRequested,
        onStage: (stage) {
          if (mounted) setState(() => _stage = stage);
        },
      );
      if (!mounted) return;
      setState(() {
        _running = false;
        _stage = '';
        _outcome = outcome;
        // 用户主动取消不算错误：只提示已取消，已收集部分照常展示。
        _error = outcome.cancelled ? null : outcome.error;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _stage = '';
        _error = '搜集失败：$e';
      });
    }
  }

  void _openIngestPreview() {
    final result = _outcome?.ingest?.result;
    if (result == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => KbIngestWizardPage(
          initialText: _topicController.text.trim(),
          precomputed: result,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aiAvailable = ref.watch(kbAiAvailableProvider).value ?? false;
    final hasStructured = _outcome?.ingest?.result != null;
    return Scaffold(
      appBar: AppBar(title: const Text('AI 搜集资料')),
      body: PageBody(
        children: [
          Text(
            '输入主题，AI 会上网查资料并整理成条目，保存前由你确认。',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppTheme.sectionGap),
          TextField(
            controller: _topicController,
            minLines: 2,
            maxLines: 4,
            enabled: !_running,
            decoration: const InputDecoration(
              labelText: '主题',
              hintText: '例如：唐朝五品官员的服饰、俸禄与上朝礼仪',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: AppTheme.controlGap),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('读取网页全文'),
            subtitle: const Text('更详细，也更慢、更费额度；一般用搜索摘要就够'),
            value: _fetchPages,
            onChanged: _running
                ? null
                : (value) => setState(() => _fetchPages = value),
          ),
          const SizedBox(height: AppTheme.controlGap),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IntensityDropdown(
                value: _intensityCode,
                enabled: !_running,
                onChanged: (code) => setState(() => _intensityCode = code),
              ),
              if (_running)
                OutlinedButton.icon(
                  onPressed: _cancelRequested
                      ? null
                      : () => setState(() => _cancelRequested = true),
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(_cancelRequested ? '正在停止…' : '停止'),
                )
              else
                FilledButton.icon(
                  onPressed: aiAvailable ? _run : null,
                  icon: const Icon(Icons.travel_explore),
                  label: const Text('开始搜集'),
                ),
            ],
          ),
          if (!aiAvailable) ...[
            const SizedBox(height: AppTheme.panelGap),
            const NoticeBar(
              '需要先在设置里填写 DeepSeek 的 API Key 并启用模型，联网搜索只有 DeepSeek 提供。',
              kind: NoticeKind.warning,
            ),
          ],
          if (_running) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(_stage, style: theme.textTheme.bodySmall),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            NoticeBar(_error!, kind: NoticeKind.error),
          ],
          if (_outcome != null && !hasStructured) ...[
            const SizedBox(height: 16),
            _SearchSummary(outcome: _outcome!),
          ],
          if (hasStructured) ...[
            const SizedBox(height: 16),
            _ResultCard(outcome: _outcome!, onPreview: _openIngestPreview),
          ],
        ],
      ),
    );
  }
}

/// 搜索完成但结构化失败时的资料摘要（完整列出，便于换主题重试或手动粘贴）。
class _SearchSummary extends StatelessWidget {
  const _SearchSummary({required this.outcome});

  final KbResearchOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '已收集 ${outcome.items.length} 条资料'
              '${outcome.fetchedPages > 0 ? '，读取全文 ${outcome.fetchedPages} 页' : ''}',
              style: theme.textTheme.titleSmall,
            ),
            if (outcome.queries.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '检索词：${outcome.queries.join('、')}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const Divider(height: 16),
            // 全部条目逐行展示；页面本身是 ListView，可滚动查看全部。
            for (final item in outcome.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title.isEmpty ? '（无标题）' : item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      [
                        if (item.siteName.isNotEmpty) item.siteName,
                        item.url,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 结构化成功卡片：条目统计 + 进入预览入库。
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.outcome, required this.onPreview});

  final KbResearchOutcome outcome;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = outcome.ingest!.result!;
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '整理完成：${result.entries.length} 个条目',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '参考了 ${outcome.items.length} 条资料，建议分类「${result.proposedCategory}」',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onPreview,
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('去预览入库'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
