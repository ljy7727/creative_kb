import 'dart:io';
import 'dart:typed_data';

import 'package:creative_kb/core/update/update_checker.dart';
import 'package:creative_kb/core/update/update_downloader.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _url = 'https://github.com/a/b/releases/download/v2/app.apk';

/// 假的下载服务器：[breakAfter] 依次指定每次连接传多少字节后断线。
class _Server implements HttpClientAdapter {
  _Server(this.data, {this.breakAfter = const [], this.supportsRange = true});

  final Uint8List data;
  final List<int> breakAfter;
  final bool supportsRange;
  String? hash;
  int connections = 0;
  final ranges = <String?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.endsWith('.sha256')) {
      return ResponseBody.fromString('$hash *app.apk', 200);
    }
    final range = options.headers['range'] as String?;
    ranges.add(range);
    final limit = connections < breakAfter.length
        ? breakAfter[connections]
        : null;
    connections++;
    var start = 0;
    if (range != null && supportsRange) {
      start = int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
      if (start >= data.length) {
        return ResponseBody.fromString('', 416);
      }
    }
    Stream<Uint8List> body() async* {
      const size = 100;
      for (var at = start; at < data.length; at += size) {
        if (limit != null && at - start >= limit) {
          throw const HttpException('Connection closed while receiving data');
        }
        yield Uint8List.sublistView(
          data,
          at,
          (at + size).clamp(0, data.length),
        );
      }
    }

    final partial = range != null && supportsRange;
    return ResponseBody(
      body(),
      partial ? 206 : 200,
      headers: {
        'content-length': ['${data.length - start}'],
        if (partial)
          'content-range': ['bytes $start-${data.length - 1}/${data.length}'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory dir;
  final data = Uint8List.fromList(List.generate(1000, (i) => i * 7 % 251));

  setUp(() => dir = Directory.systemTemp.createTempSync('update_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<File> run(
    _Server server, {
    bool withHash = true,
    List<int>? progress,
  }) async {
    final source = File('${dir.path}/source')..writeAsBytesSync(data);
    server.hash ??= await UpdateChecker.sha256OfFile(source);
    return UpdateDownloader(
      Dio()..httpClientAdapter = server,
      retryDelays: const [Duration.zero, Duration.zero],
    ).download(
      url: _url,
      sha256Url: withHash ? '$_url.sha256' : null,
      version: '2.0.0',
      directory: dir,
      onProgress: (received, total) {
        expect(total, data.length);
        progress?.add(received);
      },
    );
  }

  test('中途断线从断点接着下，进度不倒退', () async {
    final server = _Server(data, breakAfter: [300, 400]);
    final progress = <int>[];
    final file = await run(server, progress: progress);
    expect(file.readAsBytesSync(), data);
    expect(server.ranges, [null, 'bytes=300-', 'bytes=700-']);
    expect(progress, [for (var i = 1; i <= 10; i++) i * 100]);
    expect(File('${file.path}.part').existsSync(), isFalse);
  });

  test('一直断线时报错，但保留已下载部分，下次接着下', () async {
    await expectLater(
      run(_Server(data, breakAfter: [200, 0, 0, 0])),
      throwsA(isA<DioException>()),
    );
    final server = _Server(data);
    expect((await run(server)).readAsBytesSync(), data);
    expect(server.ranges, ['bytes=200-']);
  });

  test('服务器不支持断点时从头下，不会拼出坏文件', () async {
    final server = _Server(data, breakAfter: [300], supportsRange: false);
    expect((await run(server)).readAsBytesSync(), data);
  });

  test('残留部分对不上时丢掉重来', () async {
    File('${dir.path}/creative_kb-2.0.0.apk.part')
        .writeAsBytesSync(Uint8List(5000));
    expect((await run(_Server(data))).readAsBytesSync(), data);
  });

  test('校验不一致时删除并报错', () async {
    final server = _Server(data)..hash = 'a' * 64;
    await expectLater(run(server), throwsFormatException);
    expect(
      File('${dir.path}/creative_kb-2.0.0.apk.part').existsSync(),
      isFalse,
    );
  });

  test('没有校验文件时不用残留部分', () async {
    File('${dir.path}/creative_kb-2.0.0.apk.part').writeAsBytesSync([1, 2, 3]);
    final server = _Server(data);
    expect((await run(server, withHash: false)).readAsBytesSync(), data);
    expect(server.ranges, [null]);
  });

  test('已下完的不重复下载，旧版本安装包会清掉', () async {
    final old = File('${dir.path}/creative_kb-1.0.0.apk')
      ..writeAsBytesSync([1]);
    final other = File('${dir.path}/别的文件.apk')..writeAsBytesSync([1]);
    await run(_Server(data));
    final again = _Server(data);
    expect((await run(again)).readAsBytesSync(), data);
    expect(again.connections, 0);
    expect(old.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('拒绝不受信任的下载地址', () async {
    await expectLater(
      UpdateDownloader(Dio()).download(
        url: 'http://github.com/x.apk',
        sha256Url: null,
        version: '2.0.0',
        directory: dir,
        onProgress: (_, _) {},
      ),
      throwsFormatException,
    );
  });
}
