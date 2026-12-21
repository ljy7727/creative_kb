// 接口地址（API Key 不走公网明文）与更新下载地址白名单、SHA-256 校验。
import 'dart:io';

import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:creative_kb/core/update/update_checker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('接口地址：公网必须 https，本机/局域网允许 http', () {
    expect(validateProviderBaseUrl('https://api.deepseek.com/v1'), isNull);
    expect(validateProviderBaseUrl('http://localhost:11434/v1'), isNull);
    expect(validateProviderBaseUrl('http://127.0.0.1:8080'), isNull);
    expect(validateProviderBaseUrl('http://192.168.1.20:11434/v1'), isNull);
    expect(validateProviderBaseUrl('http://[::1]:8000'), isNull);
    expect(validateProviderBaseUrl('http://api.example.com/v1'), isNotNull);
    expect(validateProviderBaseUrl('http://8.8.8.8/v1'), isNotNull);
    expect(validateProviderBaseUrl('ftp://x.com'), isNotNull);
    expect(validateProviderBaseUrl('not a url'), isNotNull);
  });

  test('带 Key 的请求拒绝发往公网 http 地址', () async {
    final client = OpenAiCompatLlmClient();
    await expectLater(
      client.listModels(
        const ProviderConfig(
          name: 'x',
          baseUrl: 'http://api.example.com/v1',
          apiKey: 'sk-test',
        ),
      ),
      throwsA(isA<LlmBadRequestException>()),
    );
  });

  test('更新下载地址只接受 GitHub 的 https', () {
    expect(
      UpdateChecker.isTrustedDownloadUrl(
        'https://github.com/o/r/releases/download/v1/app.apk',
      ),
      isTrue,
    );
    expect(
      UpdateChecker.isTrustedDownloadUrl(
        'https://objects.githubusercontent.com/x/app.apk',
      ),
      isTrue,
    );
    expect(
      UpdateChecker.isTrustedDownloadUrl('http://github.com/o/r/app.apk'),
      isFalse,
    );
    expect(
      UpdateChecker.isTrustedDownloadUrl('https://evil-github.com/app.apk'),
      isFalse,
    );
    expect(
      UpdateChecker.isTrustedDownloadUrl('https://github.com.evil.io/a.apk'),
      isFalse,
    );
  });

  test('解析 sha256sum 格式并计算文件摘要', () async {
    final hex = 'a' * 64;
    expect(UpdateChecker.parseSha256('$hex  creative_kb-android.apk\n'), hex);
    expect(UpdateChecker.parseSha256('nothing here'), isNull);

    final dir = await Directory.systemTemp.createTemp('ckb_sha');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}${Platform.pathSeparator}a.txt');
    await file.writeAsString('abc');
    expect(
      await UpdateChecker.sha256OfFile(file),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });
}
