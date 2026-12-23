// 备份服务单测：导出包含备忘录图片（memos/）、导入还原、旧包兼容；
// 导入前完整校验（SQLite/版本/manifest）、暂存换入、保留 .bak 与回滚、口令包裹密钥。
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:creative_kb/core/crypto/secret_box.dart';
import 'package:creative_kb/core/storage/secure_keys.dart';
import 'package:creative_kb/features/settings/services/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

class _MemoryKeyStore implements KeyStore {
  final Map<String, String> values = {};

  @override
  Future<bool> containsKey(String key) async => values.containsKey(key);

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

/// 生成一个结构最小、能通过校验的 SQLite 库。
void writeAppDb(File file, {int userVersion = 3, String marker = 'a'}) {
  if (file.existsSync()) file.deleteSync();
  final db = sqlite3.open(file.path);
  db.execute('CREATE TABLE kb_entries (id INTEGER PRIMARY KEY, name TEXT)');
  db.execute('CREATE TABLE fragments (id INTEGER PRIMARY KEY)');
  db.execute('CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT)');
  db.execute("INSERT INTO app_settings VALUES ('marker', '$marker')");
  db.execute('PRAGMA user_version = $userVersion');
  db.close();
}

String readMarker(File file) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    return db
            .select("SELECT value FROM app_settings WHERE key = 'marker'")
            .first['value']
        as String;
  } finally {
    db.close();
  }
}

List<int> zipOf(Map<String, List<int>> entries) {
  final archive = Archive();
  entries.forEach(
    (name, bytes) => archive.addFile(ArchiveFile.bytes(name, bytes)),
  );
  return ZipEncoder().encode(archive);
}

final _manifest = utf8.encode(
  '{"version":1,"exportedAt":"2026-01-01T00:00:00"}',
);

void main() {
  late Directory root;
  late Directory schemasDir;
  late Directory memosDir;
  late Directory exportsDir;
  late File dbFile;
  late BackupService service;

  String join(String a, String b) => '$a${Platform.pathSeparator}$b';

  Future<List<int>> dbBytes({int userVersion = 3, String marker = 'b'}) async {
    final f = File(join(root.path, 'source-$marker.db'));
    writeAppDb(f, userVersion: userVersion, marker: marker);
    return f.readAsBytes();
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('creative_kb_backup');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    schemasDir = Directory(join(root.path, 'schemas'));
    memosDir = Directory(join(root.path, 'memos'));
    exportsDir = Directory(join(root.path, 'exports'));
    await schemasDir.create(recursive: true);
    await memosDir.create(recursive: true);
    dbFile = File(join(root.path, 'app.db'));
    writeAppDb(dbFile, marker: 'a');
    await File(join(schemasDir.path, 'person.json'))
        .writeAsString('{"id":"person"}', flush: true);
    await File(join(memosDir.path, '1700000000_1.jpg'))
        .writeAsBytes([9, 8, 7], flush: true);
    service = BackupService(
      dbFile: dbFile,
      schemasDir: schemasDir,
      exportsDir: exportsDir,
      memosDir: memosDir,
    );
  });

  test('导出包含 db/schema/备忘录图片与 manifest，不留 .part', () async {
    final zip = await service.exportTo(exportsDir);
    final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
    final names = archive.files
        .where((f) => f.isFile)
        .map((f) => f.name)
        .toSet();
    expect(
      names,
      containsAll(['app.db', 'manifest.json', 'schemas/person.json']),
    );
    expect(names, contains('memos/1700000000_1.jpg'));
    final image = archive.files.firstWhere(
      (f) => f.name == 'memos/1700000000_1.jpg',
    );
    expect(image.content, [9, 8, 7]);
    expect(
      exportsDir.listSync().where((f) => f.path.endsWith('.part')),
      isEmpty,
    );
  });

  test('同一秒连续导出不会互相覆盖', () async {
    final a = await service.exportTo(exportsDir);
    final b = await service.exportTo(exportsDir);
    expect(a.path, isNot(b.path));
    expect(a.existsSync() && b.existsSync(), isTrue);
  });

  test('导入还原备忘录图片；库与 schemas 暂存到重启时换入', () async {
    final zip = await service.exportTo(exportsDir);
    final imageFile = File(join(memosDir.path, '1700000000_1.jpg'));
    await imageFile.delete();
    await File(join(schemasDir.path, 'person.json')).writeAsString('{"v":2}');

    await service.importFrom(await zip.readAsBytes());

    expect(await imageFile.readAsBytes(), [9, 8, 7]);
    // schemas 不在运行中被替换，重启前保持现状。
    expect(
      await File(join(schemasDir.path, 'person.json')).readAsString(),
      '{"v":2}',
    );
    expect(File('${dbFile.path}.imported').existsSync(), isTrue);

    final applied = await BackupService.applyPendingImport(
      dbFile,
      schemasDir: schemasDir,
    );
    expect(applied, isTrue);
    expect(
      await File(join(schemasDir.path, 'person.json')).readAsString(),
      '{"id":"person"}',
    );
    expect(Directory('${schemasDir.path}.bak').existsSync(), isTrue);
  });

  test('自定义背景图随备份导出与还原', () async {
    final dir = Directory(join(root.path, 'backgrounds'))..createSync();
    final photo = File(join(dir.path, '1700000000_d40.jpg'))
      ..writeAsBytesSync([1, 2, 3]);
    final withPhotos = BackupService(
      dbFile: service.dbFile,
      schemasDir: schemasDir,
      exportsDir: exportsDir,
      backgroundsDir: dir,
    );
    final zip = await withPhotos.exportTo(exportsDir);
    photo.deleteSync();
    await withPhotos.importFrom(await zip.readAsBytes());
    expect(photo.readAsBytesSync(), [1, 2, 3]);
  });

  test('旧版导出包（无 memos 条目、无 schemas）仍可导入，保留现有 schemas', () async {
    final bytes = zipOf({
      'app.db': await dbBytes(),
      'manifest.json': _manifest,
    });
    await memosDir.delete(recursive: true);

    await service.importFrom(bytes);

    expect(memosDir.existsSync(), isFalse);
    expect(File('${dbFile.path}.imported').existsSync(), isTrue);
    expect(Directory('${schemasDir.path}.imported').existsSync(), isFalse);
  });

  group('导入前校验，失败时无任何副作用', () {
    Future<void> expectRejected(List<int> zip, Object issue) async {
      await expectLater(
        service.importFrom(zip),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.issues,
            'issues',
            contains(issue),
          ),
        ),
      );
      expect(File('${dbFile.path}.imported').existsSync(), isFalse);
      expect(File('${dbFile.path}.validating').existsSync(), isFalse);
      expect(exportsDir.existsSync(), isFalse, reason: '校验失败不应触发自动备份');
      expect(
        await File(join(schemasDir.path, 'person.json')).readAsString(),
        '{"id":"person"}',
      );
    }

    test('不是 SQLite 的 app.db', () async {
      await expectRejected(
        zipOf({'app.db': List.filled(200, 1), 'manifest.json': _manifest}),
        contains('SQLite'),
      );
    });

    test('数据库版本高于当前应用', () async {
      await expectRejected(
        zipOf({
          'app.db': await dbBytes(userVersion: 9),
          'manifest.json': _manifest,
        }),
        contains('高于当前应用'),
      );
    });

    test('缺少 manifest 或版本无效', () async {
      await expectRejected(
        zipOf({'app.db': await dbBytes()}),
        '缺少 manifest.json',
      );
      await expectRejected(
        zipOf({
          'app.db': await dbBytes(),
          'manifest.json': utf8.encode('{"version":0}'),
        }),
        'manifest 版本无效',
      );
    });

    test('Schema 不是合法 JSON', () async {
      await expectRejected(
        zipOf({
          'app.db': await dbBytes(),
          'manifest.json': _manifest,
          'schemas/bad.json': utf8.encode('{oops'),
        }),
        contains('bad.json'),
      );
    });
  });

  test('重启换入时旧库连同 WAL 保留为 .bak，回滚后恢复', () async {
    await File('${dbFile.path}-wal').writeAsBytes([1, 2, 3]);
    await service.importFrom(
      zipOf({
        'app.db': await dbBytes(marker: 'new'),
        'manifest.json': _manifest,
      }),
    );

    expect(await BackupService.applyPendingImport(dbFile), isTrue);
    expect(readMarker(dbFile), 'new');
    expect(File('${dbFile.path}.bak').existsSync(), isTrue);
    expect(await File('${dbFile.path}.bak-wal').readAsBytes(), [1, 2, 3]);
    expect(File('${dbFile.path}-wal').existsSync(), isFalse);

    await BackupService.rollbackImport(dbFile);
    expect(readMarker(dbFile), 'a');
    expect(await File('${dbFile.path}-wal').readAsBytes(), [1, 2, 3]);
    expect(await BackupService.applyPendingImport(dbFile), isFalse);
  });

  group('密码本主密钥随备份迁移', () {
    late _MemoryKeyStore sourceKeys;
    late SecretBoxService sourceBox;

    setUp(() async {
      sourceKeys = _MemoryKeyStore();
      sourceBox = SecretBoxService(store: sourceKeys);
      await sourceBox.encrypt('init');
    });

    BackupService withBox(SecretBoxService box) => BackupService(
      dbFile: dbFile,
      schemasDir: schemasDir,
      exportsDir: exportsDir,
      secretBox: box,
      keyIterations: 2000,
    );

    test('设置口令导出后，新设备输入口令可解开旧密文', () async {
      final cipher = await sourceBox.encrypt('mypassword');
      final zip = await withBox(sourceBox)
          .exportTo(exportsDir, keyPassphrase: 'backup-pass');
      final bytes = await zip.readAsBytes();
      final names = ZipDecoder().decodeBytes(bytes).files.map((f) => f.name);
      expect(names, contains(BackupService.keyEntryName));

      final targetKeys = _MemoryKeyStore();
      final target = withBox(SecretBoxService(store: targetKeys));
      await expectLater(
        target.importFrom(bytes),
        throwsA(isA<BackupKeyPassphraseRequired>()),
      );
      await expectLater(
        target.importFrom(bytes, keyPassphrase: 'nope'),
        throwsA(
          isA<BackupValidationException>().having((e) => e.issues, 'issues', [
            '备份口令不正确',
          ]),
        ),
      );
      expect(File('${dbFile.path}.imported').existsSync(), isFalse);

      await target.importFrom(bytes, keyPassphrase: 'backup-pass');
      await SecretBoxService.applyPendingKey(targetKeys, importApplied: true);
      expect(
        await SecretBoxService(store: targetKeys).decrypt(cipher),
        'mypassword',
      );
    });

    test('先导入含密钥的备份、再导入不含密钥的备份：旧的待生效密钥被丢弃', () async {
      final withKey = await withBox(sourceBox)
          .exportTo(exportsDir, keyPassphrase: 'backup-pass');
      final plain = zipOf({
        'app.db': await dbBytes(),
        'manifest.json': _manifest,
      });
      final targetKeys = _MemoryKeyStore();
      final targetBox = SecretBoxService(store: targetKeys);
      final cipher = await targetBox.encrypt('本机密码');
      final target = withBox(targetBox);
      await target.importFrom(
        await withKey.readAsBytes(),
        keyPassphrase: 'backup-pass',
      );
      await target.importFrom(plain);
      expect(
        await SecretBoxService.applyPendingKey(targetKeys, importApplied: true),
        isFalse,
      );
      expect(await SecretBoxService(store: targetKeys).decrypt(cipher), '本机密码');
    });

    test('选择跳过密钥时不改动本机密钥', () async {
      final zip = await withBox(sourceBox)
          .exportTo(exportsDir, keyPassphrase: 'backup-pass');
      final targetKeys = _MemoryKeyStore();
      await withBox(SecretBoxService(store: targetKeys))
          .importFrom(await zip.readAsBytes(), skipKey: true);
      expect(targetKeys.values, isEmpty);
    });

    test('未设置口令的导出不含密钥', () async {
      final zip = await withBox(sourceBox).exportTo(exportsDir);
      final names = ZipDecoder()
          .decodeBytes(await zip.readAsBytes())
          .files
          .map((f) => f.name);
      expect(names, isNot(contains(BackupService.keyEntryName)));
    });
  });

  test('备忘录图片路径导入后改指向本机目录（跨设备恢复）', () async {
    final source = File(join(root.path, 'other-device.db'));
    writeAppDb(source);
    final db = sqlite3.open(source.path);
    db.execute('CREATE TABLE memos (id INTEGER PRIMARY KEY, images TEXT)');
    db.execute('INSERT INTO memos VALUES (1, ?), (2, ?)', [
      jsonEncode([
        r'C:\Users\A\creative_kb\memos\1.jpg',
        '/data/u/memos/2.png',
      ]),
      '[]',
    ]);
    db.close();

    await service.importFrom(
      zipOf({
        'app.db': await source.readAsBytes(),
        'manifest.json': _manifest,
        'memos/1.jpg': [1],
        'memos/2.png': [2],
      }),
    );

    final staged = sqlite3.open('${dbFile.path}.imported');
    final rows = staged.select('SELECT images FROM memos ORDER BY id');
    expect(jsonDecode(rows[0]['images'] as String), [
      join(memosDir.path, '1.jpg'),
      join(memosDir.path, '2.png'),
    ]);
    expect(rows[1]['images'], '[]');
    staged.close();
  });

  test('连续导入时清掉上一次暂存的 Schema', () async {
    await service.importFrom(
      zipOf({
        'app.db': await dbBytes(),
        'manifest.json': _manifest,
        'schemas/old.json': utf8.encode('{"id":"old"}'),
      }),
    );
    expect(Directory('${schemasDir.path}.imported').existsSync(), isTrue);
    await service.importFrom(
      zipOf({'app.db': await dbBytes(marker: 'c'), 'manifest.json': _manifest}),
    );
    expect(Directory('${schemasDir.path}.imported').existsSync(), isFalse);
  });

  test('换入中途退出后再次启动：原库备份不会被删', () async {
    await service.importFrom(
      zipOf({
        'app.db': await dbBytes(marker: 'new'),
        'manifest.json': _manifest,
      }),
    );
    // 模拟旧库已改名、新库尚未就位时进程退出。
    await dbFile.rename('${dbFile.path}.bak');
    expect(await BackupService.applyPendingImport(dbFile), isTrue);
    expect(readMarker(dbFile), 'new');
    expect(readMarker(File('${dbFile.path}.bak')), 'a');
  });

  test('换入后保留未完成标记，直到密钥处理完毕', () async {
    await service.importFrom(
      zipOf({'app.db': await dbBytes(), 'manifest.json': _manifest}),
    );
    expect(BackupService.hasStagedImport(dbFile), isTrue);
    expect(BackupService.isImportUnfinished(dbFile), isFalse);
    await BackupService.applyPendingImport(dbFile);
    expect(BackupService.hasStagedImport(dbFile), isFalse);
    expect(BackupService.isImportUnfinished(dbFile), isTrue);
    await BackupService.finishImport(dbFile);
    expect(BackupService.isImportUnfinished(dbFile), isFalse);
  });
}
