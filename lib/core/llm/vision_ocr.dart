// 图片文字识别（OCR）：调用已配置厂商的视觉模型（OpenAI 兼容
// chat/completions，content 数组含 image_url 的 base64 data URL）。
// DeepSeek 只有部分模型能识图，与当前选用的对话模型无关，因此单独挑选。
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../db/database.dart';
import '../storage/secure_keys.dart';
import '../tasks/usage_ledger.dart';
import 'intensity.dart';
import 'providers.dart';

/// OCR 失败（面向用户的提示）。
class VisionOcrException implements Exception {
  const VisionOcrException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// OCR 结果：识别文本 + 用量。
class VisionOcrResult {
  const VisionOcrResult({
    required this.text,
    required this.providerName,
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
  });

  final String text;
  final String providerName;
  final String model;
  final int inputTokens;
  final int outputTokens;
}

/// 图片识别服务。
class VisionOcrService {
  VisionOcrService(this._db, {Dio? dio, SecureKeys? secureKeys})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 120),
              validateStatus: (code) => code != null && code < 500,
            ),
          ),
      _secureKeys = secureKeys ?? SecureKeys(),
      _ledger = UsageLedger(_db);

  static const maxImageBytes = 10 * 1024 * 1024;

  final AppDatabase _db;
  final Dio _dio;
  final SecureKeys _secureKeys;
  final UsageLedger _ledger;

  /// 视觉模型识别（modelId 含 vl/vision/4v/omni，或模型 tags 含 vision）。
  static bool looksVisionModel({
    required String modelId,
    required String tagsJson,
  }) {
    if (tagsJson.contains('vision')) return true;
    return RegExp(r'vl|vision|4v|omni', caseSensitive: false).hasMatch(modelId);
  }

  Future<VisionOcrResult> recognize(
    Uint8List imageBytes, {
    String mimeType = 'image/jpeg',
  }) async {
    if (imageBytes.isEmpty) {
      throw const VisionOcrException('图片内容为空，请重新选择');
    }
    // base64 后约 1.33 倍并整体进内存，过大图片在手机上易卡死。
    if (imageBytes.length > maxImageBytes) {
      throw const VisionOcrException('图片超过 10MB，请压缩或截取局部后再识别');
    }
    final picked = await _pickVisionModel();
    if (picked == null) {
      throw const VisionOcrException(
        '没有能识别图片的模型：先到「设置 → DeepSeek」填写 API Key 并刷新模型列表',
      );
    }
    final apiKey = await _secureKeys.read(picked.$1.keyRef!);
    if (apiKey == null || apiKey.isEmpty) {
      throw VisionOcrException('未找到厂商「${picked.$1.name}」的 API Key，请到设置中重新保存');
    }

    final urlIssue = validateProviderBaseUrl(picked.$1.baseUrl);
    if (urlIssue != null) throw VisionOcrException('识别失败：$urlIssue');

    // 额度防护（与其它 AI 任务同语义）。
    final blocked = await _ledger.blockIfExceeded(
      module: 'fragments',
      taskType: 'ocr',
      providerName: picked.$1.name,
      model: picked.$2.modelId,
    );
    if (blocked != null) throw VisionOcrException(blocked);
    final maxTokens = await _ledger.capMaxTokens(4096);

    final dataUrl = 'data:$mimeType;base64,${base64Encode(imageBytes)}';
    final watch = Stopwatch()..start();
    var inputTokens = 0;
    var outputTokens = 0;
    try {
      final response = await _dio.post<Object>(
        '${_trimBaseUrl(picked.$1.baseUrl)}/chat/completions',
        data: {
          'model': picked.$2.modelId,
          'temperature': 0,
          ReasoningEffort.key: ReasoningEffort.none,
          'max_tokens': maxTokens,
          'messages': [
            {
              'role': 'user',
              'content': [
                {
                  'type': 'text',
                  'text':
                      '识别图片中的全部文字，保持原有段落与顺序，'
                      '只输出识别到的文字，不要解释或补充。',
                },
                {
                  'type': 'image_url',
                  'image_url': {'url': dataUrl},
                },
              ],
            },
          ],
        },
        options: Options(headers: {'Authorization': 'Bearer $apiKey'}),
      );
      _ensureOk(response);
      final body = response.data;
      // 先取用量：即使没识别出文字，这次调用也已计费。
      final usage = body is Map ? body['usage'] : null;
      if (usage is Map) {
        inputTokens = (usage['prompt_tokens'] as num?)?.toInt() ?? 0;
        outputTokens = (usage['completion_tokens'] as num?)?.toInt() ?? 0;
      }
      final choices = body is Map ? body['choices'] : null;
      final message = choices is List && choices.isNotEmpty
          ? (choices.first is Map ? (choices.first as Map)['message'] : null)
          : null;
      final content = message is Map ? message['content'] : null;
      final text = _contentText(content).trim();
      if (text.isEmpty) {
        throw const VisionOcrException('未能从图片中识别出文字');
      }
      await _logUsage(
        providerName: picked.$1.name,
        model: picked.$2.modelId,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
        durationMs: watch.elapsedMilliseconds,
        status: UsageStatus.ok,
      );
      return VisionOcrResult(
        text: text,
        providerName: picked.$1.name,
        model: picked.$2.modelId,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
      );
    } on VisionOcrException catch (e) {
      await _logUsage(
        providerName: picked.$1.name,
        model: picked.$2.modelId,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
        durationMs: watch.elapsedMilliseconds,
        status: UsageStatus.error,
        error: e.message,
      );
      rethrow;
    } on DioException catch (e) {
      // Dio messages may include request headers or upstream response content.
      final code = e.response?.statusCode;
      final error = code != null
          ? _statusMessage(code)
          : '识别请求失败：网络错误（${e.type.name}）';
      await _logUsage(
        providerName: picked.$1.name,
        model: picked.$2.modelId,
        durationMs: watch.elapsedMilliseconds,
        status: UsageStatus.error,
        error: error,
      );
      throw VisionOcrException(error);
    }
  }

  Future<(ProviderRow, ModelRow)?> _pickVisionModel() async {
    final candidates = <(ProviderRow, ModelRow)>[];
    for (final provider in await _db.providersDao.getAll()) {
      final keyRef = provider.keyRef;
      if (provider.presetCode != DeepSeekProvider.code) continue;
      if (keyRef == null || keyRef.isEmpty) continue;
      for (final model in await _db.modelsDao.byProvider(provider.id)) {
        if (looksVisionModel(modelId: model.modelId, tagsJson: model.tags)) {
          candidates.add((provider, model));
        }
      }
    }
    return candidates.isEmpty ? null : candidates.first;
  }

  /// OpenAI 兼容 content 可能是字符串或分段数组，拼接其中的文本段。
  String _contentText(Object? content) {
    if (content is String) return content;
    if (content is List) {
      final buffer = StringBuffer();
      for (final part in content) {
        if (part is Map && part['text'] != null) {
          buffer.write(part['text']);
        } else if (part is String) {
          buffer.write(part);
        }
      }
      return buffer.toString();
    }
    return '';
  }

  String _trimBaseUrl(String baseUrl) => baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;

  void _ensureOk(Response<Object> response) {
    final code = response.statusCode ?? 0;
    if (code >= 200 && code < 300) return;
    throw VisionOcrException(_statusMessage(code));
  }

  static String _statusMessage(int code) => switch (code) {
    401 || 403 => '识别失败：API Key 无效或无权限（HTTP $code）',
    429 => '识别失败：请求过于频繁，请稍后重试',
    _ => '识别失败：HTTP $code',
  };

  Future<void> _logUsage({
    required String providerName,
    required String model,
    int inputTokens = 0,
    int outputTokens = 0,
    required int durationMs,
    required UsageStatus status,
    String? error,
  }) => _ledger.record(
    module: 'fragments',
    taskType: 'ocr',
    providerName: providerName,
    model: model,
    inputTokens: inputTokens,
    outputTokens: outputTokens,
    durationMs: durationMs,
    status: status,
    error: error,
  );
}
