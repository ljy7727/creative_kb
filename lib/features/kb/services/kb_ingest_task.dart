import 'dart:convert';

import '../../../core/db/database.dart';
import '../../../core/llm/intensity.dart';
import '../../../core/llm/llm_client.dart' show estimateTokens;
import '../../../core/tasks/usage_ledger.dart';
import '../models/kb_ingest_models.dart';
import '../models/kb_schema.dart';
import 'kb_ai_gateway.dart';

export '../../../core/llm/intensity.dart' show IntensityParams;

/// 入库任务执行结果（UI 据此渲染步骤 2→3）。
class KbIngestOutcome {
  const KbIngestOutcome({
    this.result,
    this.error,
    this.blocked = false,
    this.cancelled = false,
    this.attempts = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
  });

  final KbIngestResult? result;

  /// 失败原因（重试耗尽后的最终错误，展示给用户）。
  final String? error;

  /// true = 被日额度拦截（docs/02 A5）。
  final bool blocked;

  /// true = 用户主动取消，不作为错误展示。
  final bool cancelled;
  final int attempts;
  final int inputTokens;
  final int outputTokens;
}

/// 用户取消时由流式回调抛出，用来立即断开请求。
class _IngestCancelled implements Exception {
  const _IngestCancelled();
}

/// KbIngestTask（docs/02 D2 第2步）：清洗 + 分类 + 结构化。
/// JSON 校验失败自动重试 ≤2 次（共 ≤3 次调用，docs/01 第五节）；
/// 全链路写 task_queue 与 usage_log（module=kb, taskType=kb_ingest）。
class KbIngestTask {
  KbIngestTask(this._db, {required this.gateway, required this.loadSchemas})
    : _ledger = UsageLedger(_db);

  static const module = 'kb';
  static const taskType = 'kb_ingest';

  final AppDatabase _db;
  final UsageLedger _ledger;
  final KbAiGateway gateway;

  /// Schema 注册表读取器（热加载：每次执行现读目录）。
  final Future<List<KbSchema>> Function() loadSchemas;

  Future<KbIngestOutcome> run({
    required String rawText,
    required IntensityParams intensity,
    int? minMaxTokens,
    bool Function()? isCancelled,
  }) async {
    // —— 额度防护（docs/01 第三节；拦截也要留下用量记录供看板可见）。
    final blocked = await _ledger.blockIfExceeded(
      module: module,
      taskType: taskType,
      presetCode: intensity.code,
    );
    if (blocked != null) return KbIngestOutcome(blocked: true, error: blocked);

    // minMaxTokens 抬底（AI 搜集素材量大，低档位的上限会把 JSON 截断），
    // 最后再以单次上限封顶。
    var maxTokens = intensity.maxTokens;
    if (minMaxTokens != null &&
        (maxTokens == null || maxTokens < minMaxTokens)) {
      maxTokens = minMaxTokens;
    }
    maxTokens = await _ledger.capMaxTokens(maxTokens);

    // —— 队列行（可审计；向导内联执行，进度由向导页呈现）。
    final schemas = await loadSchemas();
    final categories = await _db.kbCategoriesDao.getAll();
    // 只取条目名列：提示词的 relatedEntries 校验只需名称，
    // 整表读取会把全部 contentMd 拉进内存（大库下明显变慢）。
    final knownNames = await _db.kbEntriesDao.allEntryNames();
    final system = buildSystemPrompt(
      schemas: schemas,
      categoryPaths: categories.map((c) => c.path).toList(),
      knownEntryNames: knownNames,
    );
    final baseUser = '请整理以下资料：\n\n$rawText';
    final queueId = await _db.taskQueueDao.add(
      TaskQueueCompanion.insert(
        module: module,
        taskType: taskType,
        payload: jsonEncode({
          'textLength': rawText.length,
          'intensity': intensity.code,
        }),
      ),
    );
    await _db.taskQueueDao.markRunning(queueId);

    final watch = Stopwatch()..start();
    var user = baseUser;
    var inputTokens = 0;
    var outputTokens = 0;
    var providerName = '';
    var model = '';
    String? lastError;
    var attempts = 0;
    const maxAttempts = 3; // 首次 + 重试 ≤2

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      attempts = attempt;
      final KbAiCompletion completion;
      var receivedTokens = 0;
      try {
        completion = await gateway.complete(
          system: system,
          user: user,
          temperature: intensity.temperature,
          topP: intensity.topP,
          maxTokens: maxTokens,
          extra: intensity.toChatParams().extra,
          onDelta: (delta) {
            receivedTokens += estimateTokens(delta);
            if (isCancelled?.call() ?? false) throw const _IngestCancelled();
          },
        );
      } on _IngestCancelled {
        // 断开前已生成的部分厂商照常计费，按估算值记账。
        inputTokens += estimateTokens(system) + estimateTokens(user);
        outputTokens += receivedTokens;
        await _db.taskQueueDao.markCancelled(queueId);
        final picked = await gateway.currentModel();
        await _ledger.record(
          module: module,
          taskType: taskType,
          providerName: picked?.providerName ?? providerName,
          model: picked?.model ?? model,
          presetCode: intensity.code,
          inputTokens: inputTokens,
          outputTokens: outputTokens,
          durationMs: watch.elapsedMilliseconds,
          status: UsageStatus.error,
          error: '用户取消（用量为估算值）',
        );
        return KbIngestOutcome(
          cancelled: true,
          attempts: attempt,
          inputTokens: inputTokens,
          outputTokens: outputTokens,
        );
      } catch (e) {
        lastError = '调用模型失败：$e';
        break; // 网络/鉴权类异常重试由网关层负责，这里直接失败并留痕
      }
      inputTokens += completion.inputTokens;
      outputTokens += completion.outputTokens;
      providerName = completion.providerName;
      model = completion.model;
      try {
        final result = KbIngestParser.parse(completion.text);
        await _db.taskQueueDao.markFinished(
          queueId,
          success: true,
          result: jsonEncode({
            'entries': [for (final e in result.entries) e.entryName],
            'proposedCategory': result.proposedCategory,
            'proposedSchemaId': result.proposedSchemaId,
          }),
        );
        await _ledger.record(
          module: module,
          taskType: taskType,
          providerName: completion.providerName,
          model: completion.model,
          presetCode: intensity.code,
          inputTokens: inputTokens,
          outputTokens: outputTokens,
          durationMs: watch.elapsedMilliseconds,
          status: UsageStatus.ok,
        );
        return KbIngestOutcome(
          result: result,
          attempts: attempt,
          inputTokens: inputTokens,
          outputTokens: outputTokens,
        );
      } on KbIngestValidationException catch (e) {
        lastError = e.message;
        if (attempt < maxAttempts) {
          // 校验错误拼回消息重试（docs/01 第五节）。
          final truncated =
              completion.truncated || _looksTruncated(completion.text);
          user =
              '$baseUser\n\n'
              '你上一次的输出未通过校验，错误：\n'
              '${e.issues.map((s) => '- $s').join('\n')}\n'
              '${truncated ? '你的输出疑似被长度限制截断了。请大幅压缩：cleaned 只写要点汇总（不要保留全文），'
                        'contentMd 只保留关键信息，然后重新输出。\n' : ''}'
              '请修正后重新输出，仍然只输出 JSON 对象。';
        }
      }
    }

    await _db.taskQueueDao.markFinished(
      queueId,
      success: false,
      error: lastError,
    );
    await _ledger.record(
      module: module,
      taskType: taskType,
      providerName: providerName,
      model: model,
      presetCode: intensity.code,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      durationMs: watch.elapsedMilliseconds,
      status: UsageStatus.error,
      error: lastError,
    );
    var userError = lastError;
    if (userError != null && userError.contains('不是合法 JSON')) {
      userError =
          '$userError（输出可能过长被截断：可到「设置 → 额度上限」调大单次上限，'
          '或换更简短的资料重试）';
    }
    return KbIngestOutcome(
      error: userError,
      attempts: attempts,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
    );
  }

  /// 输出疑似被 max_tokens 截断的启发式判断：JSON 既不以 } 结尾、
  /// 也没有代码围栏收尾（合法输出必居其一）。
  static bool _looksTruncated(String raw) {
    final text = raw.trimRight();
    if (text.isEmpty) return false;
    return !text.endsWith('}') && !text.endsWith('```');
  }

  /// 系统提示词（docs/02 D2/D3 契约：附分类树现状 + Schema 摘要 + 已有条目名）。
  static String buildSystemPrompt({
    required List<KbSchema> schemas,
    required List<String> categoryPaths,
    required List<String> knownEntryNames,
  }) {
    final treeDesc = categoryPaths.isEmpty
        ? '（暂无分类，proposedCategory 一律填 未分类）'
        : categoryPaths.map((p) => '- $p').join('\n');
    final schemaDesc = schemas.isEmpty
        ? '（暂无，proposedSchemaId 填 general）'
        : schemas.map((s) => s.promptDigest()).join('\n');
    final namesDesc = knownEntryNames.isEmpty
        ? '（暂无）'
        : knownEntryNames.take(300).join('、');
    return '''
你是创作资料库的资料整理助手，负责把原始创作资料清洗、结构化为知识条目。只输出一个 JSON 对象，禁止输出解释文字、开场白或 Markdown 代码围栏之外的内容。

输出结构：
{"cleaned":"清洗整理后的正文(Markdown 字符串，保留关键信息与结构，无需逐字保留全文)",
 "proposedCategory":"建议分类路径(用/分隔层级，必须从下方分类树中选择；都不合适填 未分类)",
 "proposedSchemaId":"建议 Schema id(必须从下方 Schema 列表中选择；无合适项填 general)",
 "entries":[{
   "entryName":"条目名称(简短、唯一)",
   "summary":"一句话概述",
   "contentMd":"条目正文(结构化 Markdown，可用小标题/列表)",
   "tags":["标签"],
   "relatedEntries":["关联条目名"],
   "credibility":"high|mid|low",
   "<扩展字段key>":"按条目适用 Schema 的 fields 填写"
 }]}

规则：
1. 一段资料包含多个独立主题时拆分为多个 entries；单一主题只输出一条。
2. 不得编造原文没有的事实性信息；不确定的保留原表述并在句尾加 (存疑)。
3. relatedEntries 只能引用「已有条目」列表中确定存在的名称，宁缺毋滥，没有则给空数组。
4. credibility 依据原文可信程度取 high/mid/low，无法判断填 mid。
5. 扩展字段按适用的 Schema fields 填写；number 类型填数字，markdown 类型填 Markdown 文本；不适用则省略该 key，不得发明列表之外的字段。

【分类树】
$treeDesc

【Schema 列表】
$schemaDesc

【已有条目】
$namesDesc''';
  }
}
