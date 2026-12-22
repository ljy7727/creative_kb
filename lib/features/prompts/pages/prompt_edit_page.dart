import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../shared/dialogs.dart';
import '../../../shared/page_parts.dart';
import '../../../shared/theme.dart';
import '../providers/prompts_providers.dart';
import '../services/prompt_templates.dart';

/// 新建（按类型预填四段式模板）或编辑提示词。
/// 编辑时正文有变化才落新版本；新建成功后把条目 id 作为路由结果返回。
class PromptEditPage extends ConsumerStatefulWidget {
  const PromptEditPage({super.key, this.prompt});

  /// null = 新建。
  final Prompt? prompt;

  @override
  ConsumerState<PromptEditPage> createState() => _PromptEditPageState();
}

class _PromptEditPageState extends ConsumerState<PromptEditPage> {
  late PromptType _type = widget.prompt?.type ?? PromptType.novel;
  late String _initialBody = widget.prompt?.body ?? _template(_type);
  late final _title = TextEditingController(text: widget.prompt?.title);
  late final _category = TextEditingController(text: widget.prompt?.category);
  late final _body = TextEditingController(text: _initialBody);
  bool _saving = false;

  static String _template(PromptType type) =>
      PromptSkeletonTemplates.byType(type).render();

  bool get _isNew => widget.prompt == null;

  bool get _dirty =>
      _title.text != (widget.prompt?.title ?? '') ||
      _category.text != (widget.prompt?.category ?? '') ||
      _body.text != _initialBody;

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _body.dispose();
    super.dispose();
  }

  /// 换类型只替换还没动过的模板，写了内容就保留。
  void _changeType(PromptType type) => setState(() {
    final untouched = _body.text == _initialBody;
    _type = type;
    _initialBody = _template(type);
    if (untouched) _body.text = _initialBody;
  });

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    final body = _body.text.trim();
    if (title.isEmpty || body.isEmpty) {
      showToast(context, '标题和正文都要填写');
      return;
    }
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repository = ref.read(promptRepositoryProvider);
      final category = _category.text.trim();
      final prompt = widget.prompt;
      int? createdId;
      if (prompt == null) {
        createdId = await repository.create(
          title: title,
          type: _type,
          body: body,
          category: category.isEmpty ? null : category,
        );
      } else {
        if (body != prompt.body) {
          await repository.saveNewVersion(
            promptId: prompt.id,
            body: body,
            note: '手动编辑',
          );
        }
        // category 传空串表示清空分类。
        await repository.updateMeta(
          promptId: prompt.id,
          title: title,
          category: category,
        );
      }
      if (!mounted) return;
      navigator.pop(createdId);
      messenger.showSnackBar(const SnackBar(content: Text('已保存')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(context, '保存失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    isDirty: () => _dirty && !_saving,
    label: '提示词',
    child: Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '新建提示词' : '编辑提示词'),
        actions: [
          Padding(
            padding: AppTheme.actionPadding,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
          ),
        ],
      ),
      body: PageBody(
        maxWidth: 860,
        children: [
          if (_isNew) ...[
            SegmentedButton<PromptType>(
              showSelectedIcon: false,
              segments: [
                for (final template in PromptSkeletonTemplates.all)
                  ButtonSegment(
                    value: template.type,
                    label: Text(template.name),
                  ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) => _changeType(selection.first),
            ),
            const SizedBox(height: AppTheme.sectionGap),
          ],
          TextField(
            controller: _title,
            autofocus: _isNew,
            decoration: const InputDecoration(labelText: '标题'),
          ),
          const SizedBox(height: AppTheme.panelGap),
          TextField(
            controller: _category,
            decoration: const InputDecoration(
              labelText: '分类（可不填）',
              hintText: '例如：仙侠/人物描写',
            ),
          ),
          const SizedBox(height: AppTheme.panelGap),
          TextField(
            controller: _body,
            minLines: 14,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            style: Theme.of(context).textTheme.bodyLarge,
            decoration: InputDecoration(
              labelText: '正文',
              alignLabelWithHint: true,
              helperText: _isNew
                  ? '已按模板预填，直接修改即可。会变的内容写成 {{变量名}}。'
                  : '修改正文会存成新版本，旧版本随时可以回滚。',
              helperMaxLines: 2,
            ),
          ),
        ],
      ),
    ),
  );
}
