// 本地密文封装：AES-GCM(256) + 主密钥存系统安全存储（Windows 凭据管理器 /
// Android Keystore）。密码本的字段与备注经此加密后入库，数据库内不落明文。
//
// 主密钥不随数据库走：跨设备/重装恢复时，备份包需携带「用户口令包裹的主密钥」
// （PBKDF2-HMAC-SHA256 派生包裹密钥 + AES-GCM），导入时输入口令解开，
// 先暂存为待生效密钥，下次启动随数据库一起换入（见 [applyPendingKey]）。
import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../storage/secure_keys.dart';

/// 主密钥在安全存储中的引用名。
const _masterKeyRef = 'creative_kb.secret_box.master_v1';

/// 导入备份时暂存的主密钥（重启后生效）。
const _pendingKeyRef = 'creative_kb.secret_box.master_v1.pending';

/// 口令解不开包裹密钥（口令错误或数据被改动）。
class WrappedKeyException implements Exception {
  const WrappedKeyException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 密码本主密钥不存在（重装、清除数据或导入时跳过了密钥）。
class MasterKeyMissingException implements Exception {
  const MasterKeyMissingException();

  @override
  String toString() => '未找到密码本主密钥，无法解密；请用包含密钥的备份恢复';
}

/// AES-GCM 文本加解密。密文格式：base64( nonce(12B) + cipherText + mac(16B) )。
class SecretBoxService {
  SecretBoxService({KeyStore? store})
    : _store = store ?? const SecureKeyStore();

  final KeyStore _store;

  /// 单次初始化：并发首次调用共用同一个 Future，避免各自生成密钥互相覆盖。
  Future<SecretKey>? _keyFuture;

  /// 包裹格式版本与默认 PBKDF2 迭代次数。
  static const wrapFormat = 'creative_kb.wrapped_master_key';
  static const wrapVersion = 1;
  static const defaultIterations = 120000;

  Future<SecretKey> _masterKey() => _keyFuture ??= _loadOrCreate().catchError(
    // 读取失败不缓存失败结果，下次调用可重试。
    (Object error, StackTrace stack) {
      _keyFuture = null;
      Error.throwWithStackTrace(error, stack);
    },
  );

  Future<SecretKey> _loadOrCreate() async {
    final existing = await _store.read(_masterKeyRef);
    if (existing != null && existing.isNotEmpty) {
      return SecretKey(base64Decode(existing));
    }
    final key = await AesGcm.with256bits().newSecretKey();
    await _store.write(_masterKeyRef, base64Encode(await key.extractBytes()));
    return key;
  }

  /// 是否已有主密钥（无密钥说明从未加密过任何数据，备份时无需携带）。
  Future<bool> hasMasterKey() async {
    final existing = await _store.read(_masterKeyRef);
    return existing != null && existing.isNotEmpty;
  }

  Future<String> encrypt(String plainText) async {
    final algorithm = AesGcm.with256bits();
    final key = await _masterKey();
    final nonce = algorithm.newNonce();
    final box = await algorithm.encrypt(
      utf8.encode(plainText),
      secretKey: key,
      nonce: nonce,
    );
    return base64Encode([...nonce, ...box.cipherText, ...box.mac.bytes]);
  }

  Future<String> decrypt(String payload) async {
    final raw = base64Decode(payload);
    // nonce(12) + mac(16) 为最小合法长度（空明文时 cipherText 为空）。
    if (raw.length < 12 + 16) {
      throw const FormatException('密文长度不足');
    }
    final nonce = raw.sublist(0, 12);
    final mac = raw.sublist(raw.length - 16);
    final cipher = raw.sublist(12, raw.length - 16);
    // 解密路径不得顺手生成新密钥，否则会掩盖原密钥丢失的事实。
    if (_keyFuture == null && !await hasMasterKey()) {
      throw const MasterKeyMissingException();
    }
    final algorithm = AesGcm.with256bits();
    final clear = await algorithm.decrypt(
      SecretBox(cipher, nonce: nonce, mac: Mac(mac)),
      secretKey: await _masterKey(),
    );
    return utf8.decode(clear);
  }

  // ---------------------------------------------------------------------------
  // 备份：口令包裹主密钥
  // ---------------------------------------------------------------------------

  static Future<SecretKey> _deriveWrappingKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  ).deriveKeyFromPassword(password: passphrase, nonce: salt);

  /// 用口令包裹当前主密钥；无主密钥时返回 null。
  Future<Map<String, Object>?> exportWrappedKey(
    String passphrase, {
    int iterations = defaultIterations,
  }) async {
    if (passphrase.isEmpty) throw ArgumentError('口令不能为空');
    if (!await hasMasterKey()) return null;
    final master = await (await _masterKey()).extractBytes();
    final salt = SecretKeyData.random(length: 16).bytes;
    final wrapping = await _deriveWrappingKey(passphrase, salt, iterations);
    final algorithm = AesGcm.with256bits();
    final box = await algorithm.encrypt(
      master,
      secretKey: wrapping,
      nonce: algorithm.newNonce(),
    );
    return {
      'format': wrapFormat,
      'version': wrapVersion,
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'cipher': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };
  }

  /// 用口令解开包裹的主密钥，返回原始密钥字节；口令错误抛 [WrappedKeyException]。
  static Future<List<int>> unwrapKey(
    Map<String, dynamic> json,
    String passphrase,
  ) async {
    try {
      if (json['format'] != wrapFormat ||
          (json['version'] as num?)?.toInt() != wrapVersion) {
        throw const WrappedKeyException('密钥文件格式不受支持');
      }
      final iterations = (json['iterations'] as num).toInt();
      if (iterations < 1000 || iterations > 10000000) {
        throw const WrappedKeyException('密钥文件参数异常');
      }
      final wrapping = await _deriveWrappingKey(
        passphrase,
        base64Decode(json['salt'] as String),
        iterations,
      );
      final clear = await AesGcm.with256bits().decrypt(
        SecretBox(
          base64Decode(json['cipher'] as String),
          nonce: base64Decode(json['nonce'] as String),
          mac: Mac(base64Decode(json['mac'] as String)),
        ),
        secretKey: wrapping,
      );
      if (clear.length != 32) {
        throw const WrappedKeyException('密钥长度异常');
      }
      return clear;
    } on WrappedKeyException {
      rethrow;
    } on SecretBoxAuthenticationError {
      throw const WrappedKeyException('备份口令不正确');
    } catch (_) {
      throw const WrappedKeyException('密钥文件损坏');
    }
  }

  /// 暂存导入的主密钥；当前进程继续使用旧密钥，重启后由 [applyPendingKey] 换入。
  Future<void> stagePendingKey(List<int> keyBytes) =>
      _store.write(_pendingKeyRef, base64Encode(keyBytes));

  /// 丢弃上一次导入暂存、尚未生效的主密钥（新的导入不含密钥时调用）。
  Future<void> clearPendingKey() => _store.delete(_pendingKeyRef);

  /// 启动时调用：[importApplied] 为 true（数据库已换入并成功打开）时，
  /// 用暂存密钥替换主密钥；否则丢弃暂存密钥。返回是否替换。
  static Future<bool> applyPendingKey(
    KeyStore store, {
    required bool importApplied,
  }) async {
    final pending = await store.read(_pendingKeyRef);
    if (pending == null || pending.isEmpty) return false;
    if (importApplied) {
      await store.write(_masterKeyRef, pending);
    }
    await store.delete(_pendingKeyRef);
    return importApplied;
  }
}
