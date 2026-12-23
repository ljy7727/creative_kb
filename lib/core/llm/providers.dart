/// 厂商与运行时配置（docs/02 A2）。
/// 只支持 DeepSeek；旧版本可能留下 qwen|doubao|zhipu|custom 的记录。
/// API Key 不入库：数据库只存 keyRef 引用名（buildKeyRef），密文在 secure storage。
library;

/// 生成 secure storage 的 key 引用名，形如 key_deepseek_main（docs/00 D2）。
/// providerName 归一为 [a-z0-9_] 片段；全为非 ASCII（如中文）时回落 main。
/// [taken] 为其他厂商已占用的引用名，撞名时追加序号，避免互相覆盖 Key。
String buildKeyRef({
  required String presetCode,
  required String providerName,
  Iterable<String> taken = const [],
}) {
  final slug = _slug(providerName);
  final base = 'key_${presetCode}_${slug.isEmpty ? 'main' : slug}';
  var ref = base;
  for (var i = 2; taken.contains(ref); i++) {
    ref = '${base}_$i';
  }
  return ref;
}

String _slug(String input) {
  final s = input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  return s.replaceAll(RegExp(r'^_+|_+$'), '');
}

/// LlmClient 的运行时连接配置：apiKey 已由上层从 SecureKeys 解出后注入。
class ProviderConfig {
  const ProviderConfig({
    required this.name,
    required this.baseUrl,
    required this.apiKey,
  });

  final String name;

  /// OpenAI 兼容根路径，形如 https://api.deepseek.com/v1（不含尾斜杠）。
  final String baseUrl;
  final String apiKey;
}

/// 校验厂商接口地址：须为 http/https；http 只允许本机或局域网地址
/// （本地模型服务），公网地址必须 https，避免 API Key 明文传输。
/// 返回中文错误描述，合法时返回 null。
String? validateProviderBaseUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) return 'Base URL 格式不正确';
  if (uri.scheme == 'https') return null;
  if (uri.scheme != 'http') return 'Base URL 仅支持 http/https';
  if (isLocalNetworkHost(uri.host)) return null;
  return '公网地址请使用 https（http 会明文传输 API Key）';
}

/// 主机是否为本机或局域网（localhost、环回、私网 IPv4、IPv6 环回/ULA/链路本地）。
bool isLocalNetworkHost(String host) {
  final h = host.toLowerCase();
  if (h == 'localhost' || h.endsWith('.localhost') || h.endsWith('.local')) {
    return true;
  }
  final v4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$')
      .firstMatch(h);
  if (v4 != null) {
    final a = int.parse(v4.group(1)!);
    final b = int.parse(v4.group(2)!);
    return a == 127 ||
        a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }
  final v6 = h.replaceAll('[', '').replaceAll(']', '');
  if (v6.contains(':')) {
    return v6 == '::1' ||
        v6.startsWith('fc') ||
        v6.startsWith('fd') ||
        v6.startsWith('fe80');
  }
  return false;
}

/// 唯一支持的模型厂商（docs/02 A2）。
abstract final class DeepSeekProvider {
  /// providers.presetCode 取值；其他取值是旧版本留下的厂商，不再参与 AI 调用。
  static const code = 'deepseek';
  static const displayName = 'DeepSeek';
  static const baseUrl = 'https://api.deepseek.com/v1';
}
