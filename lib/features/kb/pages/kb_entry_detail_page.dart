import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/tasks/task_runner_provider.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/formats.dart';
import '../../../shared/markdown_style.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/tag_chip_list.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
import '../models/kb_schema.dart';
import '../providers/kb_providers.dart';
import '../services/kb_entry_service.dart';
import '../services/kb_vector_task.dart';
import '../widgets/kb_widgets.dart';

/// 条目详情页（docs/02 D4）：Markdown 渲染、扩展字段表格、双向关联跳转、
/// 编辑（按 Schema 校验）、删除（连带清理 relations/embeddings/FTS）、
/// 「未向量化」标记与手动补向量。
/// 路由接线（集成收尾）：`RoutePaths.kbEntryDetail` →
/// `KbEntryDetailPage(entryId: (args as Map)[RouteArgs.entryId] as int)`。
class KbEntryDetailPage extends StatelessWidget {
  const KbEntryDetailPage({super.key, required this.entryId});

  final int entryId;

  @override
  Widget build(BuildContext context) => KbEntryDetailView(entryId: entryId);
}

class KbEntryDetailView extends ConsumerStatefulWidget {
  const KbEntryDetailView({
    super.key,
    required this.entryId,
    this.onClose,
    this.onDirtyChanged,
  });

  final int entryId;
  final VoidCallback? onClose;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<KbEntryDetailView> createState() => _KbEntryDetailViewState();
}

class _KbEntryDetailViewState extends ConsumerState<KbEntryDetailView> {
  bool _editing = false;
  bool _saving = false;
  bool _dirty = false;

  // —— 编辑态（进入编辑时才创建控制器）。
  TextEditingController? _nameCtrl;
  TextEditingController? _categoryCtrl;
  TextEditingController? _summaryCtrl;
  TextEditingController? _contentCtrl;
  TextEditingController? _tagsCtrl;
  TextEditingController? _relatedCtrl;
  Map<String, TextEditingController> _extraCtrls = {};
  Credibility? _credibility;
  String? _schemaId;

  @override
  void dispose() {
    _disposeEditControllers();
    super.dispose();
  }

  void _disposeEditControllers() {
    _nameCtrl?.dispose();
    _categoryCtrl?.dispose();
    _summaryCtrl?.dispose();
    _contentCtrl?.dispose();
    _tagsCtrl?.dispose();
    _relatedCtrl?.dispose();
    _nameCtrl = null;
    _categoryCtrl = null;
    _summaryCtrl = null;
    _contentCtrl = null;
    _tagsCtrl = null;
    _relatedCtrl = null;
    for (final ctrl in _extraCtrls.values) {
      ctrl.dispose();
    }
    _extraCtrls = {};
  }

  TextEditingController _extraController(Object? value) {
    final controller = TextEditingController(text: '${value ?? ''}');
    var previous = controller.text;
    controller.addListener(() {
      if (previous != controller.text) _markDirty();
      previous = controller.text;
    });
    return controller;
  }

  Future<void> _beginEdit(KbEntry entry) async {
    final List<KbSchema> schemas;
    try {
      schemas = await ref.read(schemaRegistryProvider.future);
    } catch (e) {
      _toast('资料模板读取失败：$e');
      return;
    }
    if (!mounted || _editing) return;
    _disposeEditControllers();
    final extra = decodeJsonObject(entry.extra);
    // 先看已填的字段属于哪个模板，都没填时再按内容推荐。
    final known =
        _guessSchema(schemas, entry) ??
        schemaById(
          schemas,
          suggestSchemaFor(
            schemas,
            '${entry.entryName}\n${entry.summary}\n${entry.contentMd}',
          ).id,
        );
    _schemaId = known?.id;
    _extraCtrls = {
      for (final field in known?.fields ?? const <KbSchemaField>[])
        field.key: _extraController(extra[field.key]),
    };
    _nameCtrl = TextEditingController(text: entry.entryName);
    _categoryCtrl = TextEditingController(text: entry.categoryPath);
    _summaryCtrl = TextEditingController(text: entry.summary);
    _contentCtrl = TextEditingController(text: entry.contentMd);
    _tagsCtrl = TextEditingController(
      text: decodeStringList(entry.tags).join('，'),
    );
    _relatedCtrl = TextEditingController(
      text: decodeStringList(entry.related).join('，'),
    );
    _credibility = entry.credibility;
    _dirty = false;
    widget.onDirtyChanged?.call(false);
    setState(() => _editing = true);
  }

  void _endEdit() {
    _disposeEditControllers();
    _dirty = false;
    widget.onDirtyChanged?.call(false);
    if (mounted) setState(() => _editing = false);
  }

  void _markDirty() {
    if (_dirty) return;
    _dirty = true;
    widget.onDirtyChanged?.call(true);
  }

  Future<void> _save(KbEntry entry) async {
    if (_saving || !_editing) return;
    final name = _nameCtrl?.text.trim() ?? '';
    if (name.isEmpty) {
      _toast('名称不能为空');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final schemas = await ref.read(schemaRegistryProvider.future);
      if (!mounted) return;
      final schema = _schemaId == null ? null : schemaById(schemas, _schemaId!);
      // Schema 字段外的原有扩展键原样保留（编辑不丢数据）。
      final extra = <String, Object?>{...decodeJsonObject(entry.extra)};
      if (schema != null) {
        for (final field in schema.fields) {
          final text = _extraCtrls[field.key]?.text.trim() ?? '';
          if (text.isEmpty) {
            extra.remove(field.key);
          } else {
            extra[field.key] = field.type == KbSchemaFieldType.number
                ? (num.tryParse(text) ?? text)
                : text;
          }
        }
        final issues = schema.validateExtra(extra);
        if (issues.isNotEmpty) {
          _toast('校验未通过：${issues.join('；')}');
          return;
        }
      }
      final tags = splitNames(_tagsCtrl?.text);
      final related = splitNames(_relatedCtrl?.text);
      final updated = entry.copyWith(
        entryName: name,
        categoryPath: _categoryCtrl?.text.trim() ?? entry.categoryPath,
        summary: _summaryCtrl?.text ?? entry.summary,
        contentMd: _contentCtrl?.text ?? entry.contentMd,
        tags: jsonEncode(tags),
        extra: jsonEncode(extra),
        credibility: Value(_credibility),
        updatedAt: DateTime.now(),
      );
      final pending = await ref
          .read(kbEntryServiceProvider)
          .updateEntry(updated, related: related);
      if (!mounted) return;
      _endEdit();
      _toast(pending.isEmpty ? '已保存' : '已保存。这些关联还没有对应的资料：${pending.join('、')}');
    } catch (e) {
      _toast('保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete(KbEntry entry) async {
    final confirmed = await confirmDanger(
      context,
      title: '删除「${entry.entryName}」？',
      message: '与其他资料的关联也会一起移除，无法恢复。',
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(kbEntryServiceProvider).deleteEntry(widget.entryId);
      if (!mounted) return;
      if (widget.onClose != null) {
        widget.onDirtyChanged?.call(false);
        widget.onClose?.call();
      } else {
        Navigator.of(context).pop();
      }
    } catch (e) {
      _toast('删除失败：$e');
    }
  }

  Future<void> _vectorizeNow(KbEntry entry) async {
    try {
      final config = await ref.read(embeddingConfigProvider.future);
      if (!mounted) return;
      if (config == null) {
        _toast('没有可用的语义检索模型');
        return;
      }
      // 统一经全局 TaskRunner 处理（与入库向导一致，避免重复消费任务行）。
      ref.read(kbQueueBridgeProvider); // 注册 kb_embed 处理器（副作用桥）
      final runner = ref.read(taskRunnerProvider);
      final taskId = await runner.enqueue(
        module: KbVectorTaskService.module,
        taskType: KbVectorTaskService.taskType,
        payload: {'entryId': entry.id, 'model': config.model},
      );
      final row = await runner.whenFinished(taskId);
      _toast(row.status == QueueTaskStatus.success ? '已支持语义检索' : '处理失败，可以稍后重试');
    } catch (e) {
      _toast('处理失败：$e');
    }
  }

  void _toast(String message) {
    if (mounted) showToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(kbDbProvider);
    if (db == null) {
      return WorkspaceDetail(
        title: '资料详情',
        onClose: widget.onClose,
        body: const Center(child: Text('数据库尚未初始化')),
      );
    }
    final entryAsync = ref.watch(kbEntryByIdProvider(widget.entryId));
    if (entryAsync.hasError && !entryAsync.hasValue) {
      return WorkspaceDetail(
        title: '资料详情',
        onClose: widget.onClose,
        body: EmptyState(
          icon: Icons.error_outline,
          title: '读取失败',
          hint: '${entryAsync.error}',
          actionLabel: '重试',
          onAction: () => ref.invalidate(kbEntryByIdProvider(widget.entryId)),
        ),
      );
    }
    if (!entryAsync.hasValue) {
      return WorkspaceDetail(
        title: '资料详情',
        onClose: widget.onClose,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final entry = entryAsync.value;
    if (entry == null) {
      return WorkspaceDetail(
        title: '资料详情',
        onClose: widget.onClose,
        body: EmptyState(
          icon: Icons.search_off,
          title: '资料不存在',
          hint: '可能已被删除。',
          actionLabel: '返回',
          onAction: widget.onClose ?? () => Navigator.of(context).pop(),
        ),
      );
    }
    final current = entry;

    final schemasAsync = ref.watch(schemaRegistryProvider);
    final schemas = schemasAsync.value ?? const <KbSchema>[];
    final editSchema = _editing && _schemaId != null
        ? schemaById(schemas, _schemaId!)
        : null;

    final body = _editing
        ? AbsorbPointer(
            absorbing: _saving,
            child: _EditForm(
              entry: current,
              schemas: schemas,
              schema: editSchema,
              nameCtrl: _nameCtrl!,
              categoryCtrl: _categoryCtrl!,
              summaryCtrl: _summaryCtrl!,
              contentCtrl: _contentCtrl!,
              tagsCtrl: _tagsCtrl!,
              relatedCtrl: _relatedCtrl!,
              extraCtrls: _extraCtrls,
              credibility: _credibility,
              schemaId: editSchema?.id,
              onPickCategory: _pickCategory,
              onDirty: _markDirty,
              onSchemaChanged: (id) {
                _markDirty();
                _changeEditSchema(current, schemas, id);
              },
              onCredibilityChanged: (value) {
                _markDirty();
                setState(() => _credibility = value);
              },
            ),
          )
        : _ViewBody(entry: current, onVectorize: () => _vectorizeNow(current));
    final detail = WorkspaceDetail(
      title: _editing ? '编辑资料' : current.entryName,
      onClose: widget.onClose,
      actions: [
        if (!_editing) ...[
          IconButton(
            tooltip: '编辑',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _beginEdit(current),
          ),
          IconButton(
            tooltip: '删除',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(current),
          ),
        ] else ...[
          TextButton(
            onPressed: _saving ? null : _endEdit,
            child: const Text('取消'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppTheme.controlGap),
            child: FilledButton(
              onPressed: _saving ? null : () => _save(current),
              child: Text(_saving ? '保存中…' : '保存'),
            ),
          ),
        ],
      ],
      body: body,
    );
    // 分栏里切换条目由列表页负责询问，独立页面由返回拦截负责。
    if (widget.onClose != null) return detail;
    return UnsavedGuard(
      isDirty: () => _editing && _dirty && !_saving,
      label: '资料',
      child: detail,
    );
  }

  Future<void> _pickCategory() async {
    final categories =
        ref.read(kbCategoriesStreamProvider).value ?? const <KbCategory>[];
    if (categories.isEmpty) {
      _toast('还没有分类，直接输入名称就会自动创建');
      return;
    }
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final category in categories)
              ListTile(
                title: Text(category.path),
                onTap: () => Navigator.of(sheetContext).pop(category.path),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted && _editing && !_saving) {
      _markDirty();
      _categoryCtrl?.text = picked;
    }
  }

  void _changeEditSchema(KbEntry entry, List<KbSchema> schemas, String? id) {
    setState(() {
      _schemaId = id;
      final extra = decodeJsonObject(entry.extra);
      final next = id == null ? null : schemaById(schemas, id);
      final oldCtrls = _extraCtrls;
      _extraCtrls = {
        for (final field in next?.fields ?? const <KbSchemaField>[])
          field.key: oldCtrls[field.key] ?? _extraController(extra[field.key]),
      };
      for (final key in oldCtrls.keys) {
        if (!_extraCtrls.containsKey(key)) oldCtrls[key]!.dispose();
      }
    });
  }
}

class _ViewBody extends ConsumerStatefulWidget {
  const _ViewBody({required this.entry, required this.onVectorize});

  final KbEntry entry;
  final Future<void> Function() onVectorize;

  @override
  ConsumerState<_ViewBody> createState() => _ViewBodyState();
}

class _ViewBodyState extends ConsumerState<_ViewBody> {
  late Future<List<KbEntry>> _relatedFuture;
  Future<EntryEmbedding?>? _vectorFuture;
  int _vectorFutureKey = -1;
  int _reloadTick = 0;
  bool _vectorizing = false;

  @override
  void initState() {
    super.initState();
    _reloadRelated();
  }

  @override
  void didUpdateWidget(covariant _ViewBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry != widget.entry) {
      _reloadRelated();
      _vectorFutureKey = -1;
      _reloadTick++;
    }
  }

  void _reloadRelated() {
    _relatedFuture = ref
        .read(kbEntryServiceProvider)
        .relatedEntriesOf(widget.entry.id);
  }

  /// 向量化状态按 (entryId, reloadTick) 记忆，避免每次 build 重建 Future 闪加载。
  Future<EntryEmbedding?> _vectorFutureFor(int entryId, int tick) {
    final db = ref.read(kbDbProvider)!;
    final key = entryId * 1000003 + tick;
    if (key != _vectorFutureKey) {
      _vectorFuture = db.embeddingsDao.byEntry(entryId);
      _vectorFutureKey = key;
    }
    return _vectorFuture!;
  }

  @override
  Widget build(BuildContext context) {
    final semanticConfig = ref.watch(embeddingConfigProvider);
    final entry = widget.entry;
    final schemas =
        ref.watch(schemaRegistryProvider).value ?? const <KbSchema>[];
    final schema = _guessSchema(schemas, entry);
    final extra = decodeJsonObject(entry.extra);
    final vectorizedFuture = _vectorFutureFor(entry.id, _reloadTick);

    return PageBody(
      children: [
        _Header(entry: entry),
        if (entry.summary.isNotEmpty)
          PageSection(title: '概述', child: SelectableText(entry.summary)),
        if (entry.contentMd.isNotEmpty)
          PageSection(
            title: '正文',
            child: MarkdownBody(
              data: entry.contentMd,
              selectable: true,
              styleSheet: markdownStyle(Theme.of(context)),
            ),
          ),
        if (extra.isNotEmpty)
          PageSection(
            title: schema?.name ?? '其他字段',
            child: _ExtraTable(extra: extra, schema: schema),
          ),
        PageSection(
          title: '关联资料',
          child: FutureBuilder<List<KbEntry>>(
            key: ValueKey('related_${entry.id}_$_reloadTick'),
            future: _relatedFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppTheme.controlGap),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                );
              }
              final linked = snapshot.data ?? const <KbEntry>[];
              final linkedNames = linked.map((e) => e.entryName).toSet();
              final pending = decodeStringList(entry.related)
                  .where((n) => n.trim().isNotEmpty && !linkedNames.contains(n))
                  .toSet()
                  .toList();
              return RelatedEntriesChips(
                linked: linked,
                pendingNames: pending,
                onNavigate: (target) => navigateToKbEntry(context, target.id),
              );
            },
          ),
        ),
        // DeepSeek 没有语义检索模型：只有旧版本配置过的才显示。
        if (semanticConfig.hasError || semanticConfig.value != null)
          PageSection(
            title: '语义检索',
            child: FutureBuilder<EntryEmbedding?>(
              key: ValueKey('vec_${entry.id}_$_reloadTick'),
              future: vectorizedFuture,
              builder: (context, snapshot) {
                final configAsync = semanticConfig;
                if (configAsync.isLoading) {
                  return const Text('正在读取设置…');
                }
                if (configAsync.hasError) {
                  return Wrap(
                    spacing: AppTheme.controlGap,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('设置读取失败'),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(embeddingConfigProvider),
                        child: const Text('重试'),
                      ),
                    ],
                  );
                }
                final config = configAsync.value;
                if (config == null) return const SizedBox.shrink();
                final row = snapshot.data;
                if (snapshot.connectionState == ConnectionState.done &&
                    row != null &&
                    row.model == config.model) {
                  return Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 16,
                        color: AppTheme.success(context),
                      ),
                      const SizedBox(width: AppTheme.smallGap),
                      const Expanded(child: Text('可以按意思搜到这条资料')),
                    ],
                  );
                }
                return Wrap(
                  spacing: AppTheme.panelGap,
                  runSpacing: AppTheme.smallGap,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('这条资料还只能按关键词搜到'),
                    TextButton.icon(
                      onPressed: _vectorizing
                          ? null
                          : () async {
                              setState(() => _vectorizing = true);
                              try {
                                await widget.onVectorize();
                              } finally {
                                if (mounted) {
                                  setState(() {
                                    _vectorizing = false;
                                    _reloadTick++;
                                  });
                                }
                              }
                            },
                      icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                      label: Text(_vectorizing ? '正在处理…' : '加入语义检索'),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

/// 按扩展字段 key 覆盖度推断条目适用的 Schema（kb_entries 不存 schema 列）。
KbSchema? _guessSchema(List<KbSchema> schemas, KbEntry entry) {
  if (schemas.isEmpty) return null;
  final extra = decodeJsonObject(entry.extra);
  KbSchema? best;
  var bestHits = -1;
  for (final schema in schemas) {
    var hits = 0;
    for (final field in schema.fields) {
      if (extra.containsKey(field.key)) hits++;
    }
    if (hits > bestHits) {
      best = schema;
      bestHits = hits;
    }
  }
  return bestHits > 0 ? best : null;
}

class _Header extends StatelessWidget {
  const _Header({required this.entry});

  final KbEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tags = decodeStringList(entry.tags);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppTheme.controlGap,
        children: [
          Text(
            [
              entry.categoryPath,
              if (entry.source?.isNotEmpty ?? false) '来源：${entry.source}',
              '更新于 ${friendlyTime(entry.updatedAt)}',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          if (entry.credibility != null)
            CredibilityBadge(credibility: entry.credibility),
          if (tags.isNotEmpty) TagChipList(tags: tags),
        ],
      ),
    );
  }
}

class _ExtraTable extends StatelessWidget {
  const _ExtraTable({required this.extra, required this.schema});

  final Map<String, Object?> extra;
  final KbSchema? schema;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Table(
      columnWidths: const {0: FractionColumnWidth(0.34), 1: FlexColumnWidth()},
      border: TableBorder.symmetric(
        inside: BorderSide(color: theme.dividerColor, width: 0.5),
      ),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        for (final key in extra.keys)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppTheme.smallGap,
                  horizontal: AppTheme.smallGap,
                ),
                child: Text(
                  schema?.fieldByKey(key)?.label ?? key,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppTheme.smallGap,
                  horizontal: AppTheme.smallGap,
                ),
                child: Text('${extra[key]}', style: theme.textTheme.bodyMedium),
              ),
            ],
          ),
      ],
    );
  }
}

/// 编辑表单（与入库向导第3步同款控件语义，docs/02 D2 第3步）。
class _EditForm extends StatelessWidget {
  const _EditForm({
    required this.entry,
    required this.schemas,
    required this.schema,
    required this.nameCtrl,
    required this.categoryCtrl,
    required this.summaryCtrl,
    required this.contentCtrl,
    required this.tagsCtrl,
    required this.relatedCtrl,
    required this.extraCtrls,
    required this.credibility,
    required this.schemaId,
    required this.onPickCategory,
    required this.onDirty,
    required this.onSchemaChanged,
    required this.onCredibilityChanged,
  });

  final KbEntry entry;
  final List<KbSchema> schemas;
  final KbSchema? schema;
  final TextEditingController nameCtrl;
  final TextEditingController categoryCtrl;
  final TextEditingController summaryCtrl;
  final TextEditingController contentCtrl;
  final TextEditingController tagsCtrl;
  final TextEditingController relatedCtrl;
  final Map<String, TextEditingController> extraCtrls;
  final Credibility? credibility;
  final String? schemaId;
  final Future<void> Function() onPickCategory;
  final VoidCallback onDirty;
  final ValueChanged<String?> onSchemaChanged;
  final ValueChanged<Credibility?> onCredibilityChanged;

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        TextFormField(
          controller: nameCtrl,
          onChanged: (_) => onDirty(),
          decoration: const InputDecoration(labelText: '名称'),
        ),
        const SizedBox(height: AppTheme.panelGap),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: categoryCtrl,
                onChanged: (_) => onDirty(),
                decoration: const InputDecoration(
                  labelText: '分类',
                  helperText: '没有的分类会自动创建，用 / 表示下一级',
                ),
              ),
            ),
            IconButton(
              tooltip: '选择已有分类',
              onPressed: onPickCategory,
              icon: const Icon(Icons.account_tree_outlined),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.panelGap),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodyMedium,
          isExpanded: true,
          initialValue: schemaId,
          decoration: const InputDecoration(labelText: '资料模板'),
          items: [
            for (final s in schemas)
              DropdownMenuItem(
                value: s.id,
                child: Text(
                  s.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onSchemaChanged,
        ),
        const SizedBox(height: AppTheme.panelGap),
        TextFormField(
          controller: summaryCtrl,
          onChanged: (_) => onDirty(),
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(labelText: '概述'),
        ),
        const SizedBox(height: AppTheme.panelGap),
        TextFormField(
          controller: contentCtrl,
          onChanged: (_) => onDirty(),
          minLines: 8,
          maxLines: 24,
          decoration: const InputDecoration(
            labelText: '正文',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: AppTheme.panelGap),
        TextFormField(
          controller: tagsCtrl,
          onChanged: (_) => onDirty(),
          decoration: const InputDecoration(labelText: '标签（用逗号隔开）'),
        ),
        const SizedBox(height: AppTheme.panelGap),
        TextFormField(
          controller: relatedCtrl,
          onChanged: (_) => onDirty(),
          decoration: const InputDecoration(labelText: '关联资料（填名称，用逗号隔开）'),
        ),
        const SizedBox(height: AppTheme.panelGap),
        DropdownButtonFormField<Credibility?>(
          style: Theme.of(context).textTheme.bodyMedium,
          isExpanded: true,
          initialValue: credibility,
          decoration: const InputDecoration(labelText: '可信度'),
          items: const [
            DropdownMenuItem<Credibility?>(value: null, child: Text('未标注')),
            DropdownMenuItem<Credibility?>(
              value: Credibility.high,
              child: Text('高'),
            ),
            DropdownMenuItem<Credibility?>(
              value: Credibility.mid,
              child: Text('中'),
            ),
            DropdownMenuItem<Credibility?>(
              value: Credibility.low,
              child: Text('低'),
            ),
          ],
          onChanged: onCredibilityChanged,
        ),
        if (schema != null && schema!.fields.isNotEmpty) ...[
          const SizedBox(height: AppTheme.sectionGap),
          Text(
            '${schema!.name}的字段',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppTheme.controlGap),
          for (final field in schema!.fields)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.panelGap),
              child: KbSchemaFieldEditor(
                field: field,
                controller: extraCtrls[field.key],
              ),
            ),
        ],
      ],
    );
  }
}
