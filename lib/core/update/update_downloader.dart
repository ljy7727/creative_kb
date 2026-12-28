import 'dart:io';

import 'package:dio/dio.dart';

import 'update_checker.dart';

/// 下载更新安装包：断了接着下，网络抖动自动重连，下完核对 SHA-256。
class UpdateDownloader {
  UpdateDownloader(
    this._dio, {
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 3),
      Duration(seconds: 6),
      Duration(seconds: 10),
    ],
  });

  final Dio _dio;

  /// 连接中断后依次等多久再接着下；只要下到了新内容就重新计数。
  final List<Duration> retryDelays;

  static final _packages = RegExp(r'^creative_kb-.*\.apk(\.part)?$');

  /// 返回可以直接安装的文件；没下完的部分留在 `.part` 里，下次接着用。
  Future<File> download({
    required String url,
    required String? sha256Url,
    required String version,
    required Directory directory,
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    if (!UpdateChecker.isTrustedDownloadUrl(url) ||
        (sha256Url != null && !UpdateChecker.isTrustedDownloadUrl(sha256Url))) {
      throw const FormatException('下载地址不受信任');
    }
    final target = File('${directory.path}/creative_kb-$version.apk');
    final part = File('${target.path}.part');
    await _removeOthers(directory, keep: {target.path, part.path});

    final expected = sha256Url == null
        ? null
        : await _retrying(() => _expectedHash(sha256Url, cancelToken));
    if (expected != null && await _matches(target, expected)) return target;
    // 没有校验值就无法确认残留部分是否完好，只能重新下。
    if (expected == null && part.existsSync()) await part.delete();

    if (expected == null || !await _matches(part, expected)) {
      await _retrying(
        () => _fetch(url, part, onProgress, cancelToken),
        progress: () => part.existsSync() ? part.lengthSync() : 0,
      );
      if (expected != null && !await _matches(part, expected)) {
        await part.delete();
        throw const FormatException('安装包校验失败（SHA-256 不一致），已删除');
      }
    }
    if (target.existsSync()) await target.delete();
    return part.rename(target.path);
  }

  Future<T> _retrying<T>(
    Future<T> Function() action, {
    int Function()? progress,
  }) async {
    var attempt = 0;
    var size = progress?.call() ?? 0;
    while (true) {
      try {
        return await action();
      } on DioException catch (error) {
        final now = progress?.call() ?? 0;
        if (now > size) attempt = 0;
        size = now;
        // 服务器明确拒绝（4xx）或用户取消，重试没有意义。
        final refused = (error.response?.statusCode ?? 500) < 500;
        if (CancelToken.isCancel(error) ||
            refused ||
            attempt >= retryDelays.length) {
          rethrow;
        }
        await Future<void>.delayed(retryDelays[attempt++]);
      }
    }
  }

  Future<String> _expectedHash(String url, CancelToken? cancelToken) async {
    final text = await _dio.get<String>(
      url,
      cancelToken: cancelToken,
      options: Options(responseType: ResponseType.plain),
    );
    return UpdateChecker.parseSha256(text.data ?? '') ??
        (throw const FormatException('校验文件格式不正确'));
  }

  Future<void> _fetch(
    String url,
    File part,
    void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  ) async {
    final have = part.existsSync() ? part.lengthSync() : 0;
    final response = await _dio.get<ResponseBody>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        headers: have > 0 ? {'range': 'bytes=$have-'} : null,
        validateStatus: (code) => code == 200 || code == 206 || code == 416,
      ),
    );
    final range = RegExp(r'^bytes (\d+)-\d+/(\d+)$')
        .firstMatch(response.headers.value('content-range') ?? '');
    final resumed = response.statusCode == 206;
    if (response.statusCode == 416 || resumed && range?.group(1) != '$have') {
      // 残留部分和服务器上的文件对不上，丢掉重来。
      await part.delete();
      throw DioException.connectionError(
        requestOptions: response.requestOptions,
        reason: '断点失效，重新下载',
      );
    }
    var received = resumed ? have : 0;
    final total = resumed
        ? int.parse(range!.group(2)!)
        : int.tryParse(response.headers.value('content-length') ?? '') ?? -1;
    final file = await part.open(
      mode: resumed ? FileMode.append : FileMode.write,
    );
    try {
      await for (final chunk in response.data!.stream) {
        await file.writeFrom(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
    } on FileSystemException {
      rethrow;
    } on IOException catch (error) {
      // 传到一半断线抛的是底层网络异常，统一成可重试的类型。
      throw DioException.connectionError(
        requestOptions: response.requestOptions,
        reason: '$error',
      );
    } finally {
      await file.close();
    }
    if (total > 0 && received < total) {
      throw DioException.connectionError(
        requestOptions: response.requestOptions,
        reason: '连接提前断开',
      );
    }
  }

  static Future<bool> _matches(File file, String expected) async =>
      file.existsSync() && await UpdateChecker.sha256OfFile(file) == expected;

  /// 旧版本的安装包每个几十 MB，不清理会一直占着缓存。
  static Future<void> _removeOthers(
    Directory directory, {
    required Set<String> keep,
  }) async {
    if (!directory.existsSync()) return;
    final names = {for (final path in keep) path.split('/').last};
    for (final entity in directory.listSync()) {
      final name = entity.uri.pathSegments.last;
      if (entity is! File ||
          !_packages.hasMatch(name) ||
          names.contains(name)) {
        continue;
      }
      try {
        await entity.delete();
      } on FileSystemException {
        // 删不掉不影响这次更新。
      }
    }
  }
}
