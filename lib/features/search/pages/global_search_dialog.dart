// 全局搜索面板（Ctrl+K）：跨模块检索 + 模块快速跳转，支持方向键与回车。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/router.dart';
import '../../../shared/breakpoints.dart';
import '../../../shared/theme.dart';
import '../../books/pages/book_detail_page.dart';
import '../../books/pages/book_reader_page.dart';
import '../../memos/pages/memo_edit_page.dart';
import '../../settings/providers/settings_providers.dart';
import '../services/global_search_service.dart';

/// 数据库未注入（纯 UI 环境）时为 null，面板只提供模块跳转。
final globalSearchServiceProvider = Provider<GlobalSearchService?>((ref) {
  final db = ref.watch(settingsDbProvider);
  return db == null ? null : GlobalSearchService(db);
});

/// 面板中的模块跳转项。
class GlobalSearchModule {
  const GlobalSearchModule({required this.title, required this.icon});
  final String title;
  final IconData icon;
}

/// 面板的选择结果：模块下标或检索命中，二者其一。
class GlobalSearchSelection {
  const GlobalSearchSelection.module(int this.moduleIndex) : hit = null;
  const GlobalSearchSelection.hit(GlobalSearchHit this.hit)
    : moduleIndex = null;

  final int? moduleIndex;
  final GlobalSearchHit? hit;
}

/// 打开全局搜索；选择模块时回调 [onModule]，选择条目时打开对应详情页。
Future<void> showGlobalSearch(
  BuildContext context, {
  required List<GlobalSearchModule> modules,
  required ValueChanged<int> onModule,
}) async {
  final compact = MediaQuery.sizeOf(context).width < AppBreakpoints.railMin;
  final selection = await showDialog<GlobalSearchSelection>(
    context: context,
    barrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.32),
    builder: (_) => compact
        ? Dialog.fullscreen(child: GlobalSearchPanel(modules: modules))
        : Dialog(
            alignment: const Alignment(0, -0.55),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: AppTheme.gutter,
              vertical: AppTheme.dialogInset,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680, maxHeight: 620),
              child: GlobalSearchPanel(modules: modules),
            ),
          ),
  );
  if (selection == null || !context.mounted) return;
  final moduleIndex = selection.moduleIndex;
  if (moduleIndex != null) {
    onModule(moduleIndex);
    return;
  }
  final db = ProviderScope.containerOf(context).read(settingsDbProvider);
  await openGlobalSearchHit(context, selection.hit!, db);
}

/// 根据命中类型打开详情页。
Future<void> openGlobalSearchHit(
  BuildContext context,
  GlobalSearchHit hit,
  AppDatabase? db,
) async {
  final navigator = Navigator.of(context);
  switch (hit.kind) {
    case GlobalSearchKind.fragment:
      await navigator.pushNamed(
        RoutePaths.fragmentDetail,
        arguments: {RouteArgs.fragmentId: hit.id},
      );
    case GlobalSearchKind.prompt:
      await navigator.pushNamed(
        RoutePaths.promptDetail,
        arguments: {RouteArgs.promptId: hit.id},
      );
    case GlobalSearchKind.kbEntry:
      await navigator.pushNamed(
        RoutePaths.kbEntryDetail,
        arguments: {RouteArgs.entryId: hit.id},
      );
    case GlobalSearchKind.book:
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: hit.id)),
      );
    case GlobalSearchKind.chapter:
      final chapter = await db?.bookChaptersDao.byId(hit.id);
      if (db == null || chapter == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('章节已不存在')));
        }
        return;
      }
      final chapters = await db.bookChaptersDao.headsOf(chapter.bookId);
      if (!context.mounted) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => BookReaderPage(
            chapters: chapters,
            initialIndex: chapters
                .indexWhere((item) => item.id == chapter.id)
                .clamp(0, chapters.length - 1),
          ),
        ),
      );
    case GlobalSearchKind.memo:
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => MemoEditPage(memoId: hit.id)),
      );
  }
}

class GlobalSearchPanel extends ConsumerStatefulWidget {
  const GlobalSearchPanel({super.key, required this.modules});

  final List<GlobalSearchModule> modules;

  @override
  ConsumerState<GlobalSearchPanel> createState() => _GlobalSearchPanelState();
}

class _GlobalSearchPanelState extends ConsumerState<GlobalSearchPanel> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;
  int _revision = 0;
  bool _loading = false;
  Object? _error;
  GlobalSearchResult? _result;
  int _highlight = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final revision = ++_revision;
    setState(() {
      _highlight = 0;
      if (value.trim().isEmpty) {
        _result = null;
        _loading = false;
        _error = null;
      }
    });
    if (value.trim().isEmpty) return;
    _debounce = Timer(
      const Duration(milliseconds: 180),
      () => _run(value, revision),
    );
  }

  Future<void> _run(String query, int revision) async {
    final service = ref.read(globalSearchServiceProvider);
    if (service == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await service.search(query);
      if (!mounted || revision != _revision) return;
      setState(() {
        _result = result;
        _loading = false;
        _highlight = 0;
      });
    } catch (e) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  List<int> get _matchedModules {
    final q = _controller.text.trim().toLowerCase();
    return [
      for (var i = 0; i < widget.modules.length; i++)
        if (q.isEmpty || widget.modules[i].title.toLowerCase().contains(q)) i,
    ];
  }

  /// 可选项的扁平列表（与渲染顺序一致），用于键盘导航。
  List<GlobalSearchSelection> get _items => [
    for (final i in _matchedModules) GlobalSearchSelection.module(i),
    if (_result != null)
      for (final hits in _result!.grouped.values)
        for (final hit in hits) GlobalSearchSelection.hit(hit),
  ];

  void _move(int delta) {
    final count = _items.length;
    if (count == 0) return;
    setState(() => _highlight = (_highlight + delta) % count);
    if (_highlight < 0) _highlight += count;
  }

  void _activate([GlobalSearchSelection? selection]) {
    // 输入刚变、结果还是旧词的：先按新词查完再打开，不打开旧结果。
    if (selection == null && (_debounce?.isActive ?? false)) {
      _debounce!.cancel();
      final revision = _revision;
      unawaited(
        _run(_controller.text, revision).then((_) {
          if (mounted && revision == _revision) _activate();
        }),
      );
      return;
    }
    if (selection == null && _loading) return;
    final items = _items;
    final chosen =
        selection ??
        (items.isEmpty ? null : items[_highlight.clamp(0, items.length - 1)]);
    if (chosen != null) Navigator.of(context).pop(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final serviceReady = ref.watch(globalSearchServiceProvider) != null;
    final items = _items;
    final query = _controller.text.trim();

    final children = <Widget>[];
    var flatIndex = 0;
    final modules = _matchedModules;
    if (modules.isNotEmpty) {
      children.add(_SectionLabel(query.isEmpty ? '前往模块' : '模块'));
      for (final i in modules) {
        final index = flatIndex++;
        final module = widget.modules[i];
        children.add(
          _ResultTile(
            key: ValueKey('global-search-module-$i'),
            icon: module.icon,
            title: module.title,
            trailing: i < 9 ? 'Ctrl+${i + 1}' : null,
            highlighted: index == _highlight,
            onTap: () => _activate(GlobalSearchSelection.module(i)),
          ),
        );
      }
    }
    final result = _result;
    if (result != null) {
      for (final entry in result.grouped.entries) {
        children.add(
          _SectionLabel('${entry.key.label} · ${entry.value.length}'),
        );
        for (final hit in entry.value) {
          final index = flatIndex++;
          children.add(
            _ResultTile(
              key: ValueKey('global-search-${hit.kind.name}-${hit.id}'),
              icon: _iconFor(hit.kind),
              title: hit.title,
              subtitle: [
                if (hit.subtitle.isNotEmpty) hit.subtitle,
                if (hit.snippet.isNotEmpty) hit.snippet,
              ].join(' · '),
              terms: GlobalSearchService.tokenize(result.query),
              highlighted: index == _highlight,
              onTap: () => _activate(GlobalSearchSelection.hit(hit)),
            ),
          );
        }
      }
    }

    Widget body;
    if (_error != null) {
      body = _Message(
        icon: Icons.error_outline,
        text: '搜索失败：$_error',
        color: scheme.error,
      );
    } else if (query.isNotEmpty &&
        !_loading &&
        result != null &&
        result.isEmpty &&
        modules.isEmpty) {
      body = _Message(icon: Icons.search_off, text: '没有找到与“$query”相关的内容');
    } else {
      body = ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(
          AppTheme.controlGap,
          AppTheme.smallGap,
          AppTheme.controlGap,
          AppTheme.panelGap,
        ),
        children: children,
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.sectionGap,
              AppTheme.sectionGap,
              AppTheme.sectionGap,
              AppTheme.controlGap,
            ),
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _move(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _move(-1),
                const SingleActivator(LogicalKeyboardKey.escape): () =>
                    Navigator.of(context).pop(),
              },
              child: TextField(
                key: const ValueKey('global-search-field'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onChanged,
                onSubmitted: (_) => _activate(),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: serviceReady
                      ? '搜索灵感、提示词、资料、书籍、备忘录，或输入模块名'
                      : '输入模块名快速跳转',
                  suffixIcon: _loading
                      ? const Padding(
                          padding: EdgeInsets.all(AppTheme.panelGap),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: '关闭',
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                ),
              ),
            ),
          ),
          Flexible(child: body),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.sectionGap,
              vertical: AppTheme.controlGap,
            ),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Text(
              '↑↓ 选择 · Enter 打开 · Esc 关闭'
              '${items.isEmpty ? '' : ' · 共 ${items.length} 项'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(GlobalSearchKind kind) => switch (kind) {
    GlobalSearchKind.fragment => Icons.lightbulb_outline,
    GlobalSearchKind.prompt => Icons.auto_awesome_outlined,
    GlobalSearchKind.kbEntry => Icons.menu_book_outlined,
    GlobalSearchKind.book => Icons.auto_stories_outlined,
    GlobalSearchKind.chapter => Icons.article_outlined,
    GlobalSearchKind.memo => Icons.sticky_note_2_outlined,
  };
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.panelGap,
        AppTheme.panelGap,
        AppTheme.panelGap,
        AppTheme.smallGap,
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    super.key,
    required this.icon,
    required this.title,
    required this.highlighted,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.terms = const [],
  });

  final List<String> terms;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tile = ListTile(
      dense: true,
      selected: highlighted,
      selectedTileColor: scheme.secondaryContainer.withValues(alpha: 0.7),
      leading: Icon(icon, size: 20),
      title: Text.rich(
        highlightTerms(title, terms, scheme),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle == null || subtitle!.isEmpty
          ? null
          : Text.rich(
              highlightTerms(subtitle!, terms, scheme),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
      trailing: trailing == null
          ? null
          : Text(
              trailing!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
      onTap: onTap,
    );
    if (!highlighted) return tile;
    // 确保键盘移动时高亮项可见。
    return _EnsureVisible(child: tile);
  }
}

/// 将文本中命中的关键词加粗并加底色（不区分大小写）。
@visibleForTesting
TextSpan highlightTerms(String text, List<String> terms, ColorScheme scheme) {
  final needles = [
    for (final t in terms)
      if (t.isNotEmpty) t.toLowerCase(),
  ];
  if (needles.isEmpty) return TextSpan(text: text);
  final lower = text.toLowerCase();
  final spans = <TextSpan>[];
  var cursor = 0;
  while (cursor < text.length) {
    var best = -1;
    var bestLen = 0;
    for (final n in needles) {
      final i = lower.indexOf(n, cursor);
      if (i >= 0 &&
          (best < 0 || i < best || (i == best && n.length > bestLen))) {
        best = i;
        bestLen = n.length;
      }
    }
    if (best < 0) break;
    if (best > cursor) spans.add(TextSpan(text: text.substring(cursor, best)));
    spans.add(
      TextSpan(
        text: text.substring(best, best + bestLen),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: scheme.primary,
          backgroundColor: scheme.primaryContainer.withValues(alpha: 0.45),
        ),
      ),
    );
    cursor = best + bestLen;
  }
  if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
  return TextSpan(children: spans);
}

class _EnsureVisible extends StatefulWidget {
  const _EnsureVisible({required this.child});
  final Widget child;

  @override
  State<_EnsureVisible> createState() => _EnsureVisibleState();
}

class _EnsureVisibleState extends State<_EnsureVisible> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: const Duration(milliseconds: 80),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(AppTheme.largeGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: color ?? scheme.onSurfaceVariant),
          const SizedBox(height: AppTheme.panelGap),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
