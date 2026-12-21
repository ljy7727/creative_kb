// 布局测试与截图共用的虚构样例数据。
import 'package:creative_kb/core/db/database.dart';
import 'package:drift/drift.dart' show TableStatements, Value;

Future<void> seedSampleLibrary(AppDatabase db) async {
  for (final (title, text, tags) in [
    ('会说谎的罗盘', '罗盘永远指向主人最害怕的地方，而不是北方。', '["#道具-法器"]'),
    ('渡口的最后一班船', '船夫每次只收一件乘客记不起来历的东西作为船费。', '["#场景-渡口","#设定-交易"]'),
    ('', '反派其实一直在替主角挡灾，直到他死后诅咒才真正降临。', '[]'),
  ]) {
    await db.fragmentsDao.add(
      FragmentsCompanion.insert(
        source: FragmentSource.manual,
        rawText: text,
        title: Value(title),
        tags: Value(tags),
      ),
    );
  }
  for (final (title, type, body, category) in [
    ('古风对话润色', PromptType.novel, '你是一位古风小说编辑，请润色以下对话：{{对话}}', '润色'),
    ('水墨山门场景', PromptType.image, '云雾中的山门，水墨风格，{{时间}}，远景构图', '场景'),
    ('章节一致性检查', PromptType.agent, '逐章核对人物称谓、时间线与道具去向。', '审稿'),
  ]) {
    await db.prompts.insertOne(
      PromptsCompanion.insert(
        title: title,
        type: type,
        body: body,
        category: Value(category),
      ),
    );
  }
  final bookId = await db.books.insertOne(
    BooksCompanion.insert(title: '写作笔记：节奏与钩子', author: const Value('自己')),
  );
  await db.bookChapters.insertOne(
    BookChaptersCompanion.insert(
      bookId: bookId,
      chapterIndex: 0,
      title: '第一章 开场',
      content: const Value('先给问题，再给人物。'),
    ),
  );
  for (final (title, content) in [
    ('第三卷待办', '补上师徒决裂的铺垫；核对灵石数量。'),
    ('投稿清单', '封面、简介、前三章、作者说明。'),
  ]) {
    await db.memos.insertOne(
      MemosCompanion.insert(title: Value(title), content: Value(content)),
    );
  }
  await db.passwordEntries.insertOne(
    PasswordEntriesCompanion.insert(name: '写作平台', fieldsEnc: 'sample'),
  );
  for (final (module, model, output) in [
    ('fragments', 'deepseek-chat', 1800),
    ('kb', 'qwen-plus', 5200),
    ('prompts', 'deepseek-chat', 2600),
  ]) {
    await db.usageLogs.insertOne(
      UsageLogsCompanion.insert(
        module: module,
        taskType: 'sample',
        providerName: '示例厂商',
        model: model,
        status: UsageStatus.ok,
        inputTokens: const Value(900),
        outputTokens: Value(output),
        costEstimate: const Value(0.02),
      ),
    );
  }
}
