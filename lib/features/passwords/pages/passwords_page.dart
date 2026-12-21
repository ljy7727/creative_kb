// 密码本列表（v0.3）：名称搜索、按更新时间倒序；条目内容加密存储。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../shared/breakpoints.dart';
import '../../../shared/empty_state.dart';
import '../../../shared/theme.dart';
import '../../../shared/workspace_frame.dart';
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
  int? _selectedEntryId;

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
          return LayoutBuilder(
            builder: (context, constraints) {
              final split = AppBreakpoints.hasMasterDetail(
                context,
                constraints.maxWidth,
              );
              final selectedId = _selectedEntryId;
              return MasterDetailLayout(
                header: WorkspaceHeader(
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
                filters: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppTheme.controlGap,
                  children: [
                    CommandSearchField(
                      controller: _searchController,
                      hintText: '搜索名称',
                      onChanged: (value) => setState(() => _keyword = value),
                    ),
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
                empty: EmptyState(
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
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final entry = visible[index];
                  return Card(
                    child: ListTile(
                      selected: split && selectedId == entry.id,
                      contentPadding: AppTheme.toolbarPadding,
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.secondaryContainer,
                        foregroundColor: theme.colorScheme.onSecondaryContainer,
                        child: const Icon(Icons.key_outlined),
                      ),
                      title: Text(
                        entry.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: AppTheme.smallGap),
                        child: Text(
                          '内容已加密\n更新 ${DateFormat('MM-dd HH:mm').format(entry.updatedAt)}',
                        ),
                      ),
                      onTap: () {
                        if (split) {
                          setState(() => _selectedEntryId = entry.id);
                          return;
                        }
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PasswordDetailPage(entryId: entry.id),
                          ),
                        );
                      },
                    ),
                  );
                },
                listWidth: 320,
                prompt: '选择一条记录查看详情',
                detail: selectedId == null
                    ? null
                    : PasswordDetailView(
                        key: ValueKey(selectedId),
                        entryId: selectedId,
                        onClose: () => setState(() => _selectedEntryId = null),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
