// 书籍导入加固：GBK 回退、BOM、IPv6 地址拦截、流式读取上限。
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:creative_kb/features/books/services/book_import_service.dart';
import 'package:dio/dio.dart';
import 'package:fast_gbk/fast_gbk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UTF-8 正常解码，带 BOM 时去除', () {
    expect(BookImportService.decodeText(utf8.encode('第一章 开端')), '第一章 开端');
    expect(
      BookImportService.decodeText([0xEF, 0xBB, 0xBF, ...utf8.encode('正文')]),
      '正文',
    );
  });

  test('GBK 编码的中文文本回退解码，不再乱码', () {
    const text = '第一章 风起青萍之末\n少年推开了山门。';
    expect(BookImportService.decodeText(gbk.encode(text)), text);
  });

  test('IPv6 特殊地址被拦截，公网地址放行', () {
    List<int> v6(List<int> tail, {List<int> head = const []}) => [
      ...head,
      ...List.filled(16 - head.length - tail.length, 0),
      ...tail,
    ];
    bool pub(List<int> b) => BookImportService.isPublicAddress(b);

    expect(pub(v6([0])), isFalse, reason: '::');
    expect(pub(v6([1])), isFalse, reason: '::1');
    expect(
      pub(v6([0xFF, 0xFF, 127, 0, 0, 1])),
      isFalse,
      reason: '::ffff:127.0.0.1',
    );
    expect(pub(v6([0xFF, 0xFF, 192, 168, 1, 2])), isFalse);
    expect(pub(v6([0xFF, 0xFF, 8, 8, 8, 8])), isTrue, reason: '::ffff:8.8.8.8');
    expect(pub(v6([10, 0, 0, 1])), isFalse, reason: '::10.0.0.1');
    expect(
      pub(v6([10, 0, 0, 1], head: [0x00, 0x64, 0xFF, 0x9B])),
      isFalse,
      reason: '64:ff9b::10.0.0.1',
    );
    expect(pub(v6([1], head: [0x20, 0x01, 0x0D, 0xB8])), isFalse);
    expect(pub(v6([0x88, 0x88], head: [0x24, 0x00, 0xCB, 0x00])), isTrue);
  });

  test('流式读取超过上限立即中止', () async {
    var emitted = 0;
    final controller = StreamController<Uint8List>();
    controller.onListen = () async {
      for (var i = 0; i < 100 && !controller.isClosed; i++) {
        emitted++;
        controller.add(Uint8List(1024));
        await Future<void>.delayed(Duration.zero);
      }
      await controller.close();
    };
    await expectLater(
      BookImportService.readLimited(ResponseBody(controller.stream, 200), 4096),
      throwsA(isA<BookImportException>()),
    );
    expect(emitted, lessThan(100));
  });

  test('声明长度超限时不读取正文', () async {
    final body = ResponseBody(
      Stream.value(Uint8List(10)),
      200,
      headers: {
        Headers.contentLengthHeader: ['99999999'],
      },
    );
    await expectLater(
      BookImportService.readLimited(body, 4096),
      throwsA(isA<BookImportException>()),
    );
  });

  test('声明体积超限时直接取消，不把响应体下载完', () async {
    var cancelled = false;
    // 永不结束的响应：若用 drain 会一直等下去。
    final controller = StreamController<Uint8List>(
      onCancel: () => cancelled = true,
    );
    final body = ResponseBody(
      controller.stream,
      200,
      headers: {
        Headers.contentLengthHeader: ['${5 * 1024 * 1024 * 1024}'],
      },
    );
    await expectLater(
      BookImportService.readLimited(
        body,
        1024,
      ).timeout(const Duration(seconds: 2)),
      throwsA(isA<BookImportException>()),
    );
    expect(cancelled, isTrue);
  });
}
