// 备忘录列表（v0.3）：标题/正文搜索、按更新时间倒序、悬浮新建。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/db/database.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/workspace_header.dart';
import '../providers/memos_providers.dart';
import 'memo_edit_page.dart';

class MemosPage extends ConsumerStatefulWidget {
  const MemosPage({super.key});

  @override
  ConsumerState<MemosPage> createState() => _MemosPageState();
}

class _MemosPageState extends ConsumerState<MemosPage> {
  final _searchController = TextEditingController();
  String _keyword = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor({int? memoId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MemoEditPage(memoId: memoId)),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _keyword = '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemsAsync = ref.watch(memosStreamProvider);
    return Scaffold(
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          icon: Icons.error_outline,
          title: '备忘录加载失败',
          hint: '$error',
          actionLabel: '重试',
          onAction: () => ref.invalidate(memosStreamProvider),
        ),
        data: (memos) {
          final keyword = _keyword.trim().toLowerCase();
          final visible = keyword.isEmpty
              ? memos
              : memos
                    .where(
                      (m) =>
                          m.title.toLowerCase().contains(keyword) ||
                          m.content.toLowerCase().contains(keyword),
                    )
                    .toList();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(
                    child: WorkspaceHeader(
                      title: '备忘录',
                      subtitle: '随手记下想法、待办与图片，留住创作中的每个细节。',
                      icon: Icons.sticky_note_2_outlined,
                      actions: [
                        FilledButton.icon(
                          onPressed: () => _openEditor(),
                          icon: const Icon(Icons.add),
                          label: const Text('新建备忘录'),
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _keyword = value),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: '搜索标题或内容',
                              suffixIcon: _keyword.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: '清空搜索',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            keyword.isEmpty
                                ? '共 ${memos.length} 条 · 含图片 ${memos.where((m) => decodeMemoImages(m.images).isNotEmpty).length} 条'
                                : '找到 ${visible.length} / ${memos.length} 条记录',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (visible.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.sticky_note_2_outlined,
                        title: memos.isEmpty ? '还没有备忘录' : '没有匹配的备忘录',
                        hint: memos.isEmpty
                            ? '新建一条备忘录，支持文本和图片保存。'
                            : '换个关键词，或清空搜索查看全部。',
                        actionLabel: memos.isEmpty ? '新建备忘录' : '清空搜索',
                        onAction: memos.isEmpty
                            ? () => _openEditor()
                            : _clearSearch,
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      sliver: SliverList.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final memo = visible[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _MemoTile(
                              memo: memo,
                              onTap: () => _openEditor(memoId: memo.id),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MemoTile extends StatelessWidget {
  const _MemoTile({required this.memo, required this.onTap});

  final MemoRow memo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imageCount = decodeMemoImages(memo.images).length;
    final title = memo.title.trim().isEmpty ? '无标题' : memo.title.trim();
    final snippet = memo.content.replaceAll('\n', ' ').trim();
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          foregroundColor: theme.colorScheme.onSecondaryContainer,
          child: Icon(
            imageCount > 0 ? Icons.photo_library_outlined : Icons.notes,
          ),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Text(
              snippet.isEmpty ? (imageCount > 0 ? '（图片备忘录）' : '（空）') : snippet,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Text(
              [
                '更新 ${DateFormat('MM-dd HH:mm').format(memo.updatedAt)}',
                if (imageCount > 0) '$imageCount 张图片',
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 解析 images JSON 数组（损坏按空处理）。
List<String> decodeMemoImages(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is List) return [for (final item in decoded) '$item'];
  } catch (_) {
    // 损坏按空处理。
  }
  return const [];
}
