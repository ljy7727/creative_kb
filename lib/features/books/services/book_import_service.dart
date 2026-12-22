// 书籍导入（v0.4）：章节切分、TXT/MD 文件导入、网页链接导入。
// 链接抓取遵循安全约束：仅 http/https；校验 host 并解析 IP，拒绝环回/私网/
// 链路本地/保留地址；手动跟随有限次重定向且每次重新校验；流式读取并在超限时立即中止。
// 文本按 UTF-8 严格解码，失败时回退 GBK（GB18030 常用子集），避免中文小说整本乱码。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fast_gbk/fast_gbk.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// 导入结果（尚未落库）。
class ImportedBook {
  const ImportedBook({
    required this.title,
    required this.author,
    required this.chapters,
    this.sourceUrl = '',
  });

  final String title;
  final String author;
  final List<ImportedChapter> chapters;
  final String sourceUrl;
}

class ImportedChapter {
  const ImportedChapter({required this.title, required this.content});

  final String title;
  final String content;
}

/// 导入失败（面向用户的提示）。
class BookImportException implements Exception {
  const BookImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BookImportService {
  BookImportService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              validateStatus: (code) => code != null && code < 400,
              maxRedirects: 0,
            ),
          );

  static const _maxHtmlBytes = 3 * 1024 * 1024;
  static const _maxRedirects = 3;

  final Dio _dio;

  /// 从 TXT/MD 文件导入；多选时每本书一条。
  /// 逐个导入文件：某个文件过大或读不出来只跳过它，不影响其余文件。
  Future<({List<ImportedBook> books, List<String> skipped})> importFiles(
    List<PlatformFile> files,
  ) async {
    final books = <ImportedBook>[];
    final skipped = <String>[];
    for (final file in files) {
      try {
        // 先看文件大小，避免把误选的超大文件整体读进内存。
        final size = await file.length();
        if (size != null && size > _maxHtmlBytes) {
          throw const BookImportException('超过 3MB');
        }
        final bytes = await file.readAsBytes();
        if (bytes.length > _maxHtmlBytes) {
          throw const BookImportException('超过 3MB');
        }
        final text = decodeText(bytes).trim();
        if (text.isEmpty) throw const BookImportException('没有文字内容');
        final dot = file.name.lastIndexOf('.');
        books.add(
          ImportedBook(
            title: dot > 0 ? file.name.substring(0, dot) : file.name,
            author: '',
            chapters: splitChapters(text),
          ),
        );
      } on BookImportException catch (error) {
        skipped.add('${file.name}（${error.message}）');
      } catch (_) {
        skipped.add('${file.name}（读取失败）');
      }
    }
    return (books: books, skipped: skipped);
  }

  /// 从网页链接导入（安全校验见文件头注释）。
  Future<ImportedBook> importUrl(String rawUrl) async {
    var url = rawUrl.trim();
    var redirects = 0;
    Response<ResponseBody> response;
    while (true) {
      await _validateUrl(url);
      try {
        response = await _dio.get<ResponseBody>(
          url,
          options: Options(
            responseType: ResponseType.stream,
            followRedirects: false,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) '
                  'Chrome/120.0 Safari/537.36',
              'Accept-Language': 'zh-CN,zh;q=0.9',
            },
          ),
        );
      } on DioException catch (e) {
        throw BookImportException('抓取失败：${e.message ?? '网络错误'}');
      }
      // validateStatus 允许 <400：3xx 会作为正常响应返回，须在此处跟随。
      final status = response.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        await _discard(response.data);
        final location = response.headers.value('location');
        if (location == null || location.isEmpty) {
          throw const BookImportException('重定向缺少目标地址');
        }
        redirects += 1;
        if (redirects > _maxRedirects) {
          throw const BookImportException('重定向次数过多');
        }
        try {
          url = Uri.parse(url).resolve(location).toString();
        } on FormatException {
          throw const BookImportException('重定向目标地址无效');
        }
        continue;
      }
      if (status >= 400) {
        await _discard(response.data);
        throw BookImportException('抓取失败：HTTP $status');
      }
      break;
    }

    final bytes = await readLimited(response.data, _maxHtmlBytes);
    if (bytes.isEmpty) {
      throw const BookImportException('页面内容为空');
    }
    final html = decodeText(bytes);
    return parseHtmlBook(html, sourceUrl: url);
  }

  /// 流式读取响应体，累计超过 [limit] 立即中止（慢速无限流也不会一直占内存）。
  static Future<Uint8List> readLimited(ResponseBody? body, int limit) async {
    if (body == null) return Uint8List(0);
    final declared = body.contentLength;
    if (declared > limit) {
      await _discard(body);
      throw const BookImportException('页面过大（>3MB），暂不支持导入');
    }
    final builder = BytesBuilder(copy: false);
    try {
      await for (final chunk in body.stream.timeout(
        const Duration(seconds: 30),
      )) {
        builder.add(chunk);
        if (builder.length > limit) {
          throw const BookImportException('页面过大（>3MB），暂不支持导入');
        }
      }
    } on BookImportException {
      rethrow;
    } catch (_) {
      throw const BookImportException('抓取失败：读取页面超时或连接中断');
    }
    return builder.takeBytes();
  }

  /// 放弃响应体：直接取消订阅。drain 会把超大或无限响应完整下载一遍。
  static Future<void> _discard(ResponseBody? body) async {
    if (body == null) return;
    try {
      await body.stream.listen((_) {}, onError: (_) {}).cancel();
    } catch (_) {}
  }

  /// UTF-8（含 BOM）严格解码；失败回退 GBK；仍失败则宽松 UTF-8。
  static String decodeText(List<int> bytes) {
    var data = bytes;
    if (data.length >= 3 &&
        data[0] == 0xEF &&
        data[1] == 0xBB &&
        data[2] == 0xBF) {
      data = data.sublist(3);
    }
    try {
      return utf8.decode(data);
    } on FormatException {
      try {
        return gbk.decode(data);
      } catch (_) {
        return utf8.decode(data, allowMalformed: true);
      }
    }
  }

  /// 章节切分：中文「第X章/回/节/卷」或 Markdown 1–3 级标题；
  /// 无标题时整篇作为一章（标题「全文」）。
  static List<ImportedChapter> splitChapters(String text) {
    final heading = RegExp(
      r'^(第[0-9一二三四五六七八九十百千万零两]+[章回节卷][^\n]*|#{1,3}\s+.+)$',
    );
    // 正文行也可能以「第二章…」开头：标题行须短且不以句读结尾。
    bool isHeading(String line) {
      final trimmed = line.trim();
      if (!heading.hasMatch(trimmed)) return false;
      if (trimmed.startsWith('#')) return true;
      if (trimmed.length > 40) return false;
      const endMarks = ['。', '，', '；', '：', ',', '.', ';'];
      for (final mark in endMarks) {
        if (trimmed.endsWith(mark)) return false;
      }
      return true;
    }

    final lines = text.split('\n');
    final chapters = <ImportedChapter>[];
    String? title;
    var sawHeading = false;
    final buffer = StringBuffer();
    void flush() {
      final content = buffer.toString().trim();
      final currentTitle = title;
      if (content.isEmpty &&
          (currentTitle == null || currentTitle.trim().isEmpty)) {
        return;
      }
      chapters.add(
        ImportedChapter(
          title: (currentTitle == null || currentTitle.trim().isEmpty)
              ? '正文'
              : currentTitle.trim(),
          content: content,
        ),
      );
      buffer.clear();
    }

    for (final line in lines) {
      final trimmed = line.trim();
      if (isHeading(trimmed)) {
        sawHeading = true;
        flush();
        title = trimmed.replaceFirst(RegExp(r'^#{1,3}\s+'), '').trim();
      } else {
        buffer.writeln(line);
      }
    }
    flush();

    if (!sawHeading) {
      return [ImportedChapter(title: '全文', content: text.trim())];
    }
    return chapters;
  }

  /// 从 HTML 中提取书名与正文（优先 #js_content / article / body）。
  ImportedBook parseHtmlBook(String html, {required String sourceUrl}) {
    final document = html_parser.parse(html);
    final title =
        document
            .querySelector('meta[property="og:title"]')
            ?.attributes['content']
            ?.trim() ??
        document.querySelector('title')?.text.trim() ??
        '未命名书籍';
    final author =
        document
            .querySelector('meta[name="author"]')
            ?.attributes['content']
            ?.trim() ??
        '';
    for (final node in document.querySelectorAll('script,style,noscript')) {
      node.remove();
    }
    final container =
        document.querySelector('#js_content') ??
        document.querySelector('article') ??
        document.body;
    if (container == null) {
      throw const BookImportException('无法解析页面正文');
    }
    final text = _domText(container);
    if (text.trim().isEmpty) {
      throw const BookImportException('页面没有可提取的文字内容');
    }
    return ImportedBook(
      title: title.isEmpty ? '未命名书籍' : title,
      author: author,
      chapters: splitChapters(text),
      sourceUrl: sourceUrl,
    );
  }

  String _domText(dom.Element container) {
    final marked = container.innerHtml.replaceAllMapped(
      RegExp(
        r'<br\s*/?>|</p>|</div>|</section>|</h[1-6]>|</li>|</blockquote>|</tr>|</pre>',
        caseSensitive: false,
      ),
      (_) => '\n',
    );
    final fragment = html_parser.parseFragment(marked);
    var text = fragment.text ?? '';
    text = text.replaceAll('\u200b', '').replaceAll('\ufeff', '');
    text = text.replaceAll(RegExp(r'[ \t\u3000]+'), ' ');
    text = text.replaceAll(RegExp(r'\n[ ]+'), '\n');
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return text.trim();
  }

  /// URL 安全校验：协议、host、DNS 解析后的地址边界（防 SSRF）。
  Future<void> _validateUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      throw const BookImportException('链接格式不正确');
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const BookImportException('仅支持 http/https 链接');
    }
    final host = uri.host.trim();
    if (host.isEmpty) {
      throw const BookImportException('链接缺少主机名');
    }
    final lower = host.toLowerCase();
    if (lower == 'localhost' || lower.endsWith('.localhost')) {
      throw const BookImportException('不允许访问本机地址');
    }
    final List<InternetAddress> addresses;
    try {
      addresses = await InternetAddress.lookup(host);
    } catch (_) {
      throw const BookImportException('无法解析该域名');
    }
    if (addresses.isEmpty) {
      throw const BookImportException('无法解析该域名');
    }
    for (final address in addresses) {
      if (!_isPublicAddress(address.rawAddress)) {
        throw const BookImportException('不允许访问内网或保留地址');
      }
    }
  }

  /// 判断原始 IP 是否公网可访问（拒绝环回/私网/链路本地/保留/组播）。
  @visibleForTesting
  static bool isPublicAddress(List<int> bytes) => _isPublicAddress(bytes);

  static bool _isPublicAddress(List<int> bytes) {
    if (bytes.length == 4) {
      final a = bytes[0];
      final b = bytes[1];
      if (a == 0 || a == 10 || a == 127) return false;
      if (a == 169 && b == 254) return false;
      if (a == 172 && b >= 16 && b <= 31) return false;
      if (a == 192 && b == 168) return false;
      if (a == 100 && b >= 64 && b <= 127) return false;
      if (a == 192 && b == 0 && bytes[2] == 0) return false;
      if (a == 198 && (b == 18 || b == 19)) return false;
      if (a >= 224) return false;
      return true;
    }
    if (bytes.length == 16) {
      final allZero = bytes.sublist(0, 15).every((v) => v == 0);
      if (allZero && (bytes[15] == 0 || bytes[15] == 1)) {
        return false; // :: 与 ::1
      }
      final first10Zero = bytes.sublist(0, 10).every((v) => v == 0);
      // ::ffff:a.b.c.d（IPv4 映射）按内嵌 IPv4 判断。
      if (first10Zero && bytes[10] == 0xFF && bytes[11] == 0xFF) {
        return _isPublicAddress(bytes.sublist(12));
      }
      // ::a.b.c.d（已废弃的 IPv4 兼容地址）一律拒绝。
      if (first10Zero && bytes[10] == 0 && bytes[11] == 0) return false;
      // 64:ff9b::/96 NAT64：按内嵌 IPv4 判断。
      if (bytes[0] == 0x00 &&
          bytes[1] == 0x64 &&
          bytes[2] == 0xFF &&
          bytes[3] == 0x9B &&
          bytes.sublist(4, 12).every((v) => v == 0)) {
        return _isPublicAddress(bytes.sublist(12));
      }
      // 2001:db8::/32 文档地址。
      if (bytes[0] == 0x20 &&
          bytes[1] == 0x01 &&
          bytes[2] == 0x0D &&
          bytes[3] == 0xB8) {
        return false;
      }
      if ((bytes[0] & 0xFE) == 0xFC) return false; // fc00::/7
      if (bytes[0] == 0xFE && (bytes[1] & 0xC0) == 0x80) {
        return false; // fe80::/10
      }
      if (bytes[0] == 0xFF) return false; // ff00::/8
      return true;
    }
    return false;
  }
}
