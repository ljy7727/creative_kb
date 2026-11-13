import 'dart:convert';

import 'package:creative_kb/core/llm/llm_client.dart';
import 'package:creative_kb/core/llm/providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_adapter.dart';

void main() {
  const provider = ProviderConfig(
    name: 'embedding-provider',
    baseUrl: 'https://example.invalid/v1',
    apiKey: 'test-key',
  );

  for (final usage in <Map<String, Object>?>[
    {'prompt_tokens': 17, 'total_tokens': 17},
    {'total_tokens': 17},
    null,
    {'prompt_tokens': -1},
  ]) {
    test('embedding usage $usage and ordered vectors', () async {
      final adapter = FakeAdapter(
        (_) async => jsonResponse(
          jsonEncode({
            'data': [
              {
                'index': 1,
                'embedding': [0, 1],
              },
              {
                'index': 0,
                'embedding': [1, 0],
              },
            ],
            'usage': ?usage,
          }),
        ),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      addTearDown(() => dio.close(force: true));
      final result = await OpenAiCompatLlmClient(dio: dio).embedWithUsage(
        provider: provider,
        model: 'embed-model',
        texts: ['abcde', 'fghij'],
      );
      expect(result.vectors, [
        [1.0, 0.0],
        [0.0, 1.0],
      ]);
      final estimated = usage == null || usage['prompt_tokens'] == -1;
      expect(result.usage.inputTokens, estimated ? 3 : 17);
      expect(result.usage.outputTokens, 0);
      expect(result.usage.estimated, estimated);
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.data, {
        'model': 'embed-model',
        'input': ['abcde', 'fghij'],
      });
    });
  }

  test('legacy embed delegates without changing the vector contract', () async {
    final adapter = FakeAdapter(
      (_) async => jsonResponse(
        '{"data":[{"index":0,"embedding":[0.25,1]}],'
        '"usage":{"prompt_tokens":7}}',
      ),
    );
    final dio = Dio()..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    final LlmClient client = OpenAiCompatLlmClient(dio: dio);
    expect(
      await client.embed(
        provider: provider,
        model: 'embed-model',
        texts: ['x'],
      ),
      [
        [0.25, 1.0],
      ],
    );
    expect(adapter.requests, hasLength(1));
  });
}
