// 密码本列表（v0.3）：名称搜索、按更新时间倒序；条目内容加密存储。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../shared/empty_state.dart';
import '../../../shared/workspace_header.dart';
import '../providers/passwords_providers.dart';
import 'password_detail_page.dart';
import 'password_edit_page.dart';

class PasswordsPage extends ConsumerStatefulWidget {
  const PasswordsPage({super.key});

  @override
  ConsumerState<PasswordsPage> createState() => _PasswordsPageState();
}

class _PasswordsPageState extends ConsumerState<PasswordsPage> {
  final _searchController = TextEditingController();
  String _keyword = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor({int? entryId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PasswordEditPage(entryId: entryId),
      ),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _keyword = '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemsAsync = ref.watch(passwordEntriesStreamProvider);
    return Scaffold(
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          icon: Icons.error_outline,
          title: '密码本加载失败',
          hint: '$error',
          actionLabel: '重试',
          onAction: () => ref.invalidate(passwordEntriesStreamProvider),
        ),
        data: (entries) {
          final keyword = _keyword.trim().toLowerCase();
          final visible = keyword.isEmpty
              ? entries
              : entries
                    .where((e) => e.name.toLowerCase().contains(keyword))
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
                      title: '密码本',
                      subtitle: '集中管理账号资料，自定义字段与备注在本地加密保存。',
                      icon: Icons.key_outlined,
                      actions: [
                        FilledButton.icon(
                          onPressed: () => _openEditor(),
                          icon: const Icon(Icons.add),
                          label: const Text('新建条目'),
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
                              hintText: '搜索名称',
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
                                ? '共 ${entries.length} 条 · 字段与备注加密存储'
                                : '找到 ${visible.length} / ${entries.length} 条记录',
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
                        icon: Icons.key_outlined,
                        title: entries.isEmpty ? '密码本还是空的' : '没有匹配的条目',
                        hint: entries.isEmpty
                            ? '新建一条记录，自定义账号、密码等字段；字段与备注加密保存在本地。'
                            : '换个关键词，或清空搜索查看全部。',
                        actionLabel: entries.isEmpty ? '新建条目' : '清空搜索',
                        onAction: entries.isEmpty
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
                          final entry = visible[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(16),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      theme.colorScheme.secondaryContainer,
                                  foregroundColor:
                                      theme.colorScheme.onSecondaryContainer,
                                  child: const Icon(Icons.key_outlined),
                                ),
                                title: Text(
                                  entry.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    '内容已加密\n更新 ${DateFormat('MM-dd HH:mm').format(entry.updatedAt)}',
                                  ),
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        PasswordDetailPage(entryId: entry.id),
                                  ),
                                ),
                              ),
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
