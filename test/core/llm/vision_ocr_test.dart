// 视觉 OCR 单测：请求形状（OpenAI 兼容多模态）、模型选择、结果解析、无模型提示。
import 'dart:convert';
import 'dart:typed_data';

import 'package:creative_kb/core/db/app_setting_keys.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/llm/vision_ocr.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/core/tasks/cost_estimator.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'fake_adapter.dart';

class _MemoryKeyStore implements KeyStore {
  final Map<String, String> values = {};

  @override
  Future<bool> containsKey(String key) async => values.containsKey(key);

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  late AppDatabase db;
  late _MemoryKeyStore keyStore;

  setUp(() async {
    db = AppDatabase.inMemory();
    keyStore = _MemoryKeyStore();
    final providerId = await db.providersDao.add(
      ProvidersCompanion.insert(
        name: 'DeepSeek',
        baseUrl: 'https://api.deepseek.com/v1',
        keyRef: const Value('key_ds'),
        presetCode: 'deepseek',
      ),
    );
    await db.modelsDao.upsertModelId(
      providerId: providerId,
      modelId: 'qwen-vl-max',
      displayName: 'Qwen VL Max',
    );
    await keyStore.write('key_ds', 'sk-ds');
  });

  tearDown(() => db.close());

  test('识别：请求带 base64 图片与鉴权头，结果取 content，记账写 ocr 行', () async {
    await CostEstimator(db).save([
      const ModelPrice(
        model: 'qwen-vl-max',
        inputPerMillion: 2,
        outputPerMillion: 4,
      ),
    ]);
    final adapter = FakeAdapter(
      (options) async => ResponseBody.fromString(
        jsonEncode({
          'choices': [
            {
              'message': {'content': '识别到的第一行\n第二行'},
            },
          ],
          'usage': {'prompt_tokens': 1200, 'completion_tokens': 30},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    final service = VisionOcrService(
      db,
      dio: Dio()..httpClientAdapter = adapter,
      secureKeys: SecureKeys(store: keyStore),
    );
    final result = await service.recognize(
      Uint8List.fromList([1, 2, 3, 4]),
      mimeType: 'image/png',
    );
    expect(result.text, '识别到的第一行\n第二行');
    expect(result.model, 'qwen-vl-max');

    final request = adapter.requests.single;
    expect(request.path, contains('/chat/completions'));
    expect(request.headers['Authorization'], 'Bearer sk-ds');
    final body = request.data as Map;
    expect(body['model'], 'qwen-vl-max');
    expect(body['reasoning_effort'], 'none');
    final messages = body['messages'] as List;
    final content = (messages.single as Map)['content'] as List;
    final imagePart = content.firstWhere(
      (part) => (part as Map)['type'] == 'image_url',
    ) as Map;
    final url = (imagePart['image_url'] as Map)['url'] as String;
    expect(url, startsWith('data:image/png;base64,'));
    expect(url, endsWith(base64Encode([1, 2, 3, 4])));

    final rows = await db.usageLogDao.recent(limit: 10);
    final ocrRow = rows.single;
    expect(ocrRow.taskType, 'ocr');
    expect(ocrRow.module, 'fragments');
    expect(ocrRow.inputTokens, 1200);
    expect(ocrRow.outputTokens, 30);
    expect(ocrRow.status, UsageStatus.ok);
    expect(ocrRow.error, isNull);
    expect(ocrRow.costEstimate, closeTo(0.00252, 0.000000001));
  });

  test('日额度达到上限：不请求网络，仅新增一条 blocked 且不增加 token', () async {
    await db.appSettingsDao.set(AppSettingKeys.dailyMaxTokens, '100');
    await db.usageLogDao.add(
      UsageLogsCompanion.insert(
        module: 'fragments',
        taskType: 'ocr',
        providerName: 'DeepSeek',
        model: 'qwen-vl-max',
        inputTokens: const Value(90),
        outputTokens: const Value(10),
        status: UsageStatus.ok,
      ),
    );
    final adapter = FakeAdapter(
      (_) async => throw StateError('Quota must block before HTTP'),
    );
    final service = VisionOcrService(
      db,
      dio: Dio()..httpClientAdapter = adapter,
      secureKeys: SecureKeys(store: keyStore),
    );
    await expectLater(
      service.recognize(Uint8List.fromList([1])),
      throwsA(
        isA<VisionOcrException>().having(
          (e) => e.message,
          'message',
          contains('额度已用尽'),
        ),
      ),
    );
    expect(adapter.requests, isEmpty);
    final rows = await db.usageLogDao.recent();
    expect(rows, hasLength(2));
    final row = rows.where((r) => r.status == UsageStatus.blocked).single;
    expect(row.module, 'fragments');
    expect(row.taskType, 'ocr');
    expect(row.model, 'qwen-vl-max');
    expect(row.inputTokens, 0);
    expect(row.outputTokens, 0);
    expect(row.costEstimate, isNull);
    expect(row.error, contains('额度已用尽'));
    expect(await db.usageLogDao.todayTokens(), 100);
  });

  const statusHints = {
    400: 'HTTP 400',
    401: 'API Key 无效或无权限（HTTP 401）',
    403: 'API Key 无效或无权限（HTTP 403）',
    429: '请求过于频繁，请稍后重试',
    500: 'HTTP 500',
  };
  for (final MapEntry(key: status, value: hint) in statusHints.entries) {
    test('HTTP $status 经 _ensureOk 拒绝：只写一条 error，不保存响应密钥', () async {
      final adapter = FakeAdapter(
        (_) async => jsonResponse(
          jsonEncode({
            'message': 'Authorization: Bearer sk-ds response-secret',
          }),
          statusCode: status,
        ),
      );
      final service = VisionOcrService(
        db,
        dio: Dio(BaseOptions(validateStatus: (_) => true))
          ..httpClientAdapter = adapter,
        secureKeys: SecureKeys(store: keyStore),
      );
      await expectLater(
        service.recognize(Uint8List.fromList([1])),
        throwsA(
          isA<VisionOcrException>().having(
            (e) => e.message,
            'message',
            '识别失败：$hint',
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      final row = (await db.usageLogDao.recent()).single;
      expect(row.status, UsageStatus.error);
      expect(row.taskType, 'ocr');
      expect(row.inputTokens, 0);
      expect(row.outputTokens, 0);
      expect(row.costEstimate, isNull);
      expect(row.error, '识别失败：$hint');
    });
  }

  for (final body in [
    <String, Object?>{},
    <String, Object?>{'choices': <Object?>[]},
    <String, Object?>{
      'choices': [
        {
          'message': {'content': ' \n '},
        },
      ],
    },
  ]) {
    test('缺失或空识别正文 ${jsonEncode(body)}：只写一条 error', () async {
      final adapter = FakeAdapter((_) async => jsonResponse(jsonEncode(body)));
      final service = VisionOcrService(
        db,
        dio: Dio()..httpClientAdapter = adapter,
        secureKeys: SecureKeys(store: keyStore),
      );
      await expectLater(
        service.recognize(Uint8List.fromList([1])),
        throwsA(
          isA<VisionOcrException>().having(
            (e) => e.message,
            'message',
            '未能从图片中识别出文字',
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      final row = (await db.usageLogDao.recent()).single;
      expect(row.status, UsageStatus.error);
      expect(row.error, '未能从图片中识别出文字');
      expect(row.inputTokens, 0);
      expect(row.outputTokens, 0);
    });
  }

  test('网络异常：仅记录安全摘要，不保存 Dio message 中的请求头或密钥', () async {
    final adapter = FakeAdapter(
      (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'Authorization: Bearer sk-ds response-secret',
      ),
    );
    final service = VisionOcrService(
      db,
      dio: Dio()..httpClientAdapter = adapter,
      secureKeys: SecureKeys(store: keyStore),
    );
    const summary = '识别请求失败：网络错误（connectionError）';
    await expectLater(
      service.recognize(Uint8List.fromList([1])),
      throwsA(
        isA<VisionOcrException>().having((e) => e.message, 'message', summary),
      ),
    );
    expect(adapter.requests, hasLength(1));
    final row = (await db.usageLogDao.recent()).single;
    expect(row.status, UsageStatus.error);
    expect(row.error, summary);
    expect(row.inputTokens, 0);
    expect(row.outputTokens, 0);
  });

  test('无视觉模型 → 明确提示去设置 DeepSeek', () async {
    // 替换为纯文本模型。
    final provider = (await db.providersDao.getAll()).single;
    await db.modelsDao.removeByProvider(provider.id);
    await db.modelsDao.upsertModelId(
      providerId: provider.id,
      modelId: 'qwen-plus',
      displayName: 'Qwen Plus',
    );
    final service = VisionOcrService(
      db,
      dio: Dio()
        ..httpClientAdapter = FakeAdapter(
          (options) async => ResponseBody.fromString('{}', 200),
        ),
      secureKeys: SecureKeys(store: keyStore),
    );
    await expectLater(
      service.recognize(Uint8List.fromList([1])),
      throwsA(
        isA<VisionOcrException>().having(
          (e) => e.message,
          'message',
          contains('没有能识别图片的模型'),
        ),
      ),
    );
  });

  test('上游 401 → 可读异常', () async {
    final service = VisionOcrService(
      db,
      dio: Dio()
        ..httpClientAdapter = FakeAdapter(
          (options) async => ResponseBody.fromString(
            jsonEncode({'message': 'invalid key'}),
            401,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        ),
      secureKeys: SecureKeys(store: keyStore),
    );
    await expectLater(
      service.recognize(Uint8List.fromList([1])),
      throwsA(isA<VisionOcrException>()),
    );
    final row = (await db.usageLogDao.recent()).single;
    expect(row.status, UsageStatus.error);
    expect(row.error, '识别失败：API Key 无效或无权限（HTTP 401）');
  });
}
