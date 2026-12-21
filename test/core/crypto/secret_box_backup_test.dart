// 主密钥：并发首次初始化只生成一把；口令包裹/解开；暂存密钥换入与丢弃。
import 'package:creative_kb/core/crypto/secret_box.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:flutter_test/flutter_test.dart';

class _SlowKeyStore implements KeyStore {
  final Map<String, String> values = {};
  int writes = 0;

  @override
  Future<bool> containsKey(String key) async => values.containsKey(key);

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async {
    // 读写之间留出间隙，模拟真实安全存储的异步延迟。
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return values[key];
  }

  @override
  Future<void> write(String key, String? value) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    writes++;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  test('并发首次加密只生成一把主密钥，所有密文都能解开', () async {
    final store = _SlowKeyStore();
    final box = SecretBoxService(store: store);
    final payloads = await Future.wait([
      for (var i = 0; i < 8; i++) box.encrypt('secret-$i'),
    ]);
    expect(store.writes, 1);
    final fresh = SecretBoxService(store: store);
    for (var i = 0; i < 8; i++) {
      expect(await fresh.decrypt(payloads[i]), 'secret-$i');
    }
  });

  test('口令包裹主密钥：正确口令解开，错误口令报错', () async {
    final store = _SlowKeyStore();
    final box = SecretBoxService(store: store);
    expect(await box.exportWrappedKey('pass-123', iterations: 2000), isNull);
    final cipher = await box.encrypt('账号密码');

    final wrapped = await box.exportWrappedKey('pass-123', iterations: 2000);
    expect(wrapped, isNotNull);
    final keyBytes = await SecretBoxService.unwrapKey(wrapped!, 'pass-123');
    expect(keyBytes.length, 32);
    await expectLater(
      SecretBoxService.unwrapKey(wrapped, 'wrong'),
      throwsA(
        isA<WrappedKeyException>().having(
          (e) => e.message,
          'message',
          '备份口令不正确',
        ),
      ),
    );

    // 另一台设备：暂存 → 启动时换入后能解开旧密文。
    final other = _SlowKeyStore();
    await SecretBoxService(store: other).stagePendingKey(keyBytes);
    expect(
      await SecretBoxService.applyPendingKey(other, importApplied: true),
      isTrue,
    );
    expect(await SecretBoxService(store: other).decrypt(cipher), '账号密码');
    expect(other.values.length, 1, reason: '暂存密钥应在换入后删除');
  });

  test('导入未生效时丢弃暂存密钥，保留原主密钥', () async {
    final store = _SlowKeyStore();
    final box = SecretBoxService(store: store);
    final cipher = await box.encrypt('原密文');
    await box.stagePendingKey(List.filled(32, 7));
    expect(
      await SecretBoxService.applyPendingKey(store, importApplied: false),
      isFalse,
    );
    expect(await SecretBoxService(store: store).decrypt(cipher), '原密文');
    expect(store.values.length, 1);
  });
}
