// 数据备份与恢复（docs/02 模块E「数据」分组）：
// 导出 = app.db 快照（VACUUM INTO，一致性快照不阻塞连接）+ schemas/*.json + manifest；
// 导入 = 选择 zip → 校验 manifest、SQLite 完整性与 schema 版本 → 先自动导出一份备份 →
// 暂存库文件与 schemas，提示用户立即重启（drift 连接在进程内不可热切换）。
// 重启时 applyPendingImport 把旧库连同 WAL 改名为 app.db.bak 后换入；
// 新库打开失败时 rollbackImport 自动回滚。
// 主密钥可用口令包裹后随包携带（secret/master_key.json），使密码本能跨设备恢复。
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;

import '../../../core/crypto/secret_box.dart';

/// 导出包内清单（导入时校验版本与必需条目）。
class BackupManifest {
  static const currentVersion = 1;

  const BackupManifest({
    required this.version,
    required this.exportedAt,
    this.appVersion,
  });

  factory BackupManifest.fromJson(Map<String, dynamic> json) => BackupManifest(
    version: (json['version'] as num?)?.toInt() ?? 0,
    exportedAt: (json['exportedAt'] as String?) ?? '',
    appVersion: json['appVersion'] as String?,
  );

  final int version;
  final String exportedAt;
  final String? appVersion;

  Map<String, dynamic> toJson() => {
    'version': version,
    'exportedAt': exportedAt,
    if (appVersion != null) 'appVersion': appVersion,
  };
}

/// 导入校验失败（中文问题列表，UI 直接展示）。
class BackupValidationException implements Exception {
  const BackupValidationException(this.issues);

  final List<String> issues;

  @override
  String toString() => '导入包校验失败：${issues.join('；')}';
}

/// 导入包携带了口令包裹的主密钥，需要用户输入备份口令（或选择跳过）。
class BackupKeyPassphraseRequired implements Exception {
  const BackupKeyPassphraseRequired();

  @override
  String toString() => '该备份包含加密的密码本密钥，需要输入备份口令';
}

class BackupService {
  BackupService({
    required this.dbFile,
    required this.schemasDir,
    required this.exportsDir,
    this.memosDir,
    this.backgroundsDir,
    this.appVersion,
    this.snapshotDb,
    this.markdownExporter,
    this.secretBox,
    this.maxSchemaVersion = 3,
    this.keyIterations = SecretBoxService.defaultIterations,
  });

  /// drift 主库文件（app.db）。
  final File dbFile;

  /// Schema 注册表目录（schemas/）。
  final Directory schemasDir;

  /// 导出落盘目录（exports/，不存在自动创建）。
  final Directory exportsDir;

  /// 备忘录图片目录（memos/，库内只存路径，图片不打包就会在恢复后丢失；
  /// null 时跳过（测试或旧环境））。
  final Directory? memosDir;

  /// 自定义背景图目录（backgrounds/），设置里只存文件名。
  final Directory? backgroundsDir;

  /// 打进 manifest 的应用版本（package_info，可空）。
  final String? appVersion;

  /// SQLite 一致性快照执行器（页面层注入 drift `VACUUM INTO` 包装；
  /// 未注入时退化为文件复制，纯单测环境注入假快照）。
  final Future<void> Function(File target)? snapshotDb;
  final Future<Map<String, String>> Function(File snapshot)? markdownExporter;

  /// 主密钥服务：导出时按口令包裹主密钥，导入时解开并暂存。null 时不处理密钥。
  final SecretBoxService? secretBox;

  /// 当前应用支持的最高数据库 schemaVersion（导入包更高时拒绝）。
  final int maxSchemaVersion;

  /// 包裹主密钥的 PBKDF2 迭代次数（测试可调低）。
  final int keyIterations;

  static const _dbEntryName = 'app.db';
  static const _manifestEntryName = 'manifest.json';
  static const _schemasPrefix = 'schemas/';
  static const _memosPrefix = 'memos/';
  static const _backgroundsPrefix = 'backgrounds/';
  static const keyEntryName = 'secret/master_key.json';

  /// 包内单个条目的解压上限（防止异常包耗尽内存）。
  static const maxEntryBytes = 512 * 1024 * 1024;

  static const _sqliteHeader = 'SQLite format 3\u0000';

  /// 导出全量 zip 到 [destination]：`藏墨阁-备份-<时间戳>.zip`。
  /// 提供 [keyPassphrase] 时用其包裹密码本主密钥一并导出，换设备也能解开。
  /// 先写 `.part` 再改名，中途失败不会留下看似完整的备份；同秒重名自动加序号。
  Future<File> exportTo(Directory destination, {String? keyPassphrase}) async {
    await destination.create(recursive: true);
    final stamp = _timestamp();
    final file = _uniqueFile(destination, '藏墨阁-备份-$stamp', '.zip');
    final archive = Archive();

    final snapshot = File(
      p.join(
        destination.path,
        '.snapshot-${p.basenameWithoutExtension(file.path)}.db',
      ),
    );
    try {
      await _createSnapshot(snapshot);
      archive.addFile(_entryFromFile(snapshot, _dbEntryName));
      final exportMarkdown = markdownExporter;
      if (exportMarkdown != null) {
        final documents = await exportMarkdown(snapshot);
        for (final document in documents.entries) {
          archive.addFile(ArchiveFile.string(document.key, document.value));
        }
      }
    } finally {
      if (snapshot.existsSync()) await snapshot.delete();
    }

    if (schemasDir.existsSync()) {
      for (final entity in schemasDir.listSync()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.json')) {
          archive.addFile(
            _entryFromFile(entity, '$_schemasPrefix${p.basename(entity.path)}'),
          );
        }
      }
    }

    // 备忘录图片：库内只存路径，必须随包带走，否则恢复后图片全部丢失。
    // 自定义背景图同样只存了文件名。
    for (final (images, prefix) in [
      (memosDir, _memosPrefix),
      (backgroundsDir, _backgroundsPrefix),
    ]) {
      if (images == null || !images.existsSync()) continue;
      for (final entity in images.listSync()) {
        if (entity is File) {
          archive.addFile(
            _entryFromFile(entity, '$prefix${p.basename(entity.path)}'),
          );
        }
      }
    }

    final box = secretBox;
    var keyIncluded = false;
    if (box != null && keyPassphrase != null && keyPassphrase.isNotEmpty) {
      final wrapped = await box.exportWrappedKey(
        keyPassphrase,
        iterations: keyIterations,
      );
      if (wrapped != null) {
        archive.addFile(ArchiveFile.string(keyEntryName, jsonEncode(wrapped)));
        keyIncluded = true;
      }
    }

    final manifest = BackupManifest(
      version: BackupManifest.currentVersion,
      exportedAt: DateTime.now().toIso8601String(),
      appVersion: appVersion,
    );
    archive.addFile(
      ArchiveFile.string(
        _manifestEntryName,
        const JsonEncoder.withIndent('  ').convert({
          ...manifest.toJson(),
          'schemaVersion': maxSchemaVersion,
          'keyIncluded': keyIncluded,
        }),
      ),
    );

    final bytes = ZipEncoder().encode(archive);
    final part = File('${file.path}.part');
    try {
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
    } finally {
      if (part.existsSync()) await part.delete();
    }
    return file;
  }

  Future<void> _createSnapshot(File target) async {
    final snapshot = snapshotDb;
    if (snapshot != null) {
      await snapshot(target);
      return;
    }
    if (!dbFile.existsSync()) {
      await target.writeAsBytes(const []);
      return;
    }
    // 未注入 executor 的退化路径：直接复制（导出为低频操作，占用风险可接受）。
    if (target.existsSync()) await target.delete();
    await target.writeAsBytes(await dbFile.readAsBytes(), flush: true);
  }

  /// 导入 zip：全部校验通过后才产生副作用。
  /// 1. manifest、数据库（文件头 + quick_check + schema 版本）、schema JSON、密钥口令；
  /// 2. 自动备份当前数据到 exports/；
  /// 3. 库文件暂存为 `app.db.imported`、schemas 暂存到 `schemas.imported/`，
  ///    重启时由 [applyPendingImport] 换入；备忘录图片直接补写（只增不删）。
  ///
  /// 包内带有加密主密钥时：[keyPassphrase] 为空且未 [skipKey] → 抛
  /// [BackupKeyPassphraseRequired]；口令错误 → [BackupValidationException]。
  Future<File> importFrom(
    List<int> zipBytes, {
    String? keyPassphrase,
    bool skipKey = false,
  }) async {
    final issues = <String>[];
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      throw const BackupValidationException(['不是合法的 zip 包']);
    }

    Map<String, dynamic>? manifestJson;
    ArchiveFile? dbEntry;
    ArchiveFile? keyEntry;
    final schemaEntries = <ArchiveFile>[];
    final memoEntries = <ArchiveFile>[];
    final backgroundEntries = <ArchiveFile>[];
    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.size > maxEntryBytes) {
        issues.add('条目 ${file.name} 过大');
        continue;
      }
      if (file.name == _dbEntryName) {
        dbEntry = file;
      } else if (file.name == _manifestEntryName) {
        try {
          manifestJson =
              jsonDecode(utf8.decode(file.content)) as Map<String, dynamic>;
        } catch (_) {
          issues.add('manifest.json 损坏');
        }
      } else if (file.name == keyEntryName) {
        keyEntry = file;
      } else if (file.name.startsWith(_schemasPrefix) &&
          file.name.toLowerCase().endsWith('.json')) {
        schemaEntries.add(file);
      } else if (file.name.startsWith(_memosPrefix)) {
        memoEntries.add(file);
      } else if (file.name.startsWith(_backgroundsPrefix)) {
        backgroundEntries.add(file);
      }
    }
    if (dbEntry == null) issues.add('缺少 $_dbEntryName（不是本应用的导出包）');
    final manifest = manifestJson == null
        ? null
        : BackupManifest.fromJson(manifestJson);
    if (manifestJson == null && !issues.contains('manifest.json 损坏')) {
      issues.add('缺少 manifest.json');
    }
    if (manifest != null) {
      if (manifest.version < 1) {
        issues.add('manifest 版本无效');
      } else if (manifest.version > BackupManifest.currentVersion) {
        issues.add(
          '导出包版本（${manifest.version}）高于当前应用支持版本'
          '（${BackupManifest.currentVersion}），请先升级应用',
        );
      }
    }
    for (final entry in schemaEntries) {
      try {
        jsonDecode(utf8.decode(entry.content));
      } catch (_) {
        issues.add('Schema ${p.basename(entry.name)} 不是合法 JSON');
      }
    }
    if (issues.isNotEmpty) throw BackupValidationException(issues);

    // 密钥口令先于任何写入校验，口令错误时不产生副作用。
    List<int>? importedKey;
    final box = secretBox;
    if (keyEntry != null && box != null && !skipKey) {
      if (keyPassphrase == null || keyPassphrase.isEmpty) {
        throw const BackupKeyPassphraseRequired();
      }
      try {
        importedKey = await SecretBoxService.unwrapKey(
          jsonDecode(utf8.decode(keyEntry.content)) as Map<String, dynamic>,
          keyPassphrase,
        );
      } on WrappedKeyException catch (e) {
        throw BackupValidationException([e.message]);
      } on FormatException {
        throw const BackupValidationException(['密钥文件损坏']);
      }
    }

    // 数据库：写临时文件后用 SQLite 实际打开校验，通过才暂存。
    await dbFile.parent.create(recursive: true);
    final validating = File('${dbFile.path}.validating');
    await validating.writeAsBytes(dbEntry!.content, flush: true);
    try {
      final dbIssues = validateDatabaseFile(
        validating,
        maxSchemaVersion: maxSchemaVersion,
      );
      if (dbIssues.isNotEmpty) throw BackupValidationException(dbIssues);

      // 操作前自动备份当前数据（docs/02 模块E）。
      final backup = await exportTo(exportsDir);

      if (memosDir != null) _relocateMemoImages(validating, memosDir!);

      // 连续导入时先清掉上一次的全部暂存，避免不同备份的库/密钥/Schema 混用。
      final staged = File('${dbFile.path}.imported');
      if (staged.existsSync()) await staged.delete();
      final stagedSchemas = _stagedSchemasDir(schemasDir);
      if (stagedSchemas.existsSync()) {
        await stagedSchemas.delete(recursive: true);
      }
      if (importedKey != null) {
        await box!.stagePendingKey(importedKey);
      } else {
        await box?.clearPendingKey();
      }

      if (schemaEntries.isNotEmpty) {
        await stagedSchemas.create(recursive: true);
        for (final entry in schemaEntries) {
          final out = File(p.join(stagedSchemas.path, p.basename(entry.name)));
          await out.writeAsBytes(entry.content, flush: true);
        }
      }

      // 还原备忘录图片和背景图（旧版导出包没有这些条目则跳过）。
      for (final (images, entries) in [
        (memosDir, memoEntries),
        (backgroundsDir, backgroundEntries),
      ]) {
        if (images == null || entries.isEmpty) continue;
        await images.create(recursive: true);
        for (final entry in entries) {
          final name = p.basename(entry.name);
          if (name.isEmpty) continue;
          final out = File(p.join(images.path, name));
          await out.writeAsBytes(entry.content, flush: true);
        }
      }

      // 最后一步才放上库文件：它的存在即代表本次导入已完整暂存。
      await validating.rename(staged.path);
      return backup;
    } finally {
      if (validating.existsSync()) await validating.delete();
    }
  }

  /// 备忘录图片在库中存绝对路径：换设备或换用户名后路径失效，
  /// 导入时统一改指向本机的 [imagesDir]。
  static void _relocateMemoImages(File file, Directory imagesDir) {
    final db = sql.sqlite3.open(file.path);
    try {
      final hasMemos = db.select(
        "SELECT 1 FROM sqlite_master WHERE type='table' AND name='memos'",
      );
      if (hasMemos.isEmpty) return;
      for (final row in db.select('SELECT id, images FROM memos')) {
        final Object? decoded;
        try {
          decoded = jsonDecode('${row['images']}');
        } on FormatException {
          continue;
        }
        if (decoded is! List || decoded.isEmpty) continue;
        // p.windows 同时识别两种分隔符，可解析任一平台导出的路径。
        final moved = [
          for (final path in decoded)
            p.join(imagesDir.path, p.windows.basename('$path')),
        ];
        db.execute('UPDATE memos SET images = ? WHERE id = ?', [
          jsonEncode(moved),
          row['id'],
        ]);
      }
    } finally {
      db.close();
    }
  }

  /// 用 SQLite 只读打开并校验：文件头、`PRAGMA quick_check`、
  /// `user_version`（1..[maxSchemaVersion]）与核心表存在。返回问题列表（空 = 通过）。
  static List<String> validateDatabaseFile(
    File file, {
    required int maxSchemaVersion,
  }) {
    final issues = <String>[];
    final bytes = file.existsSync() ? file.lengthSync() : 0;
    if (bytes < 100) return ['数据库文件为空或过小'];
    final header = file.openSync();
    try {
      final head = String.fromCharCodes(header.readSync(16));
      if (head != _sqliteHeader) return ['app.db 不是 SQLite 数据库'];
    } finally {
      header.closeSync();
    }
    sql.Database? db;
    try {
      db = sql.sqlite3.open(file.path, mode: sql.OpenMode.readOnly);
      final check = db.select('PRAGMA quick_check');
      final ok =
          check.length == 1 && check.first.values.first.toString() == 'ok';
      if (!ok) issues.add('数据库完整性校验未通过');
      final version = db.select('PRAGMA user_version').first.values.first;
      final userVersion = version is int ? version : 0;
      if (userVersion < 1) {
        issues.add('数据库缺少版本信息（不是本应用的数据库）');
      } else if (userVersion > maxSchemaVersion) {
        issues.add('数据库版本（$userVersion）高于当前应用（$maxSchemaVersion），请先升级应用');
      }
      final tables = db.select(
        "SELECT name FROM sqlite_master WHERE type='table' AND name IN "
        "('kb_entries','fragments','app_settings')",
      );
      if (tables.length < 3) issues.add('数据库缺少必需的数据表');
    } on sql.SqliteException catch (e) {
      issues.add('数据库无法打开：${e.message}');
    } finally {
      db?.close();
    }
    return issues;
  }

  static Directory _stagedSchemasDir(Directory schemasDir) =>
      Directory('${schemasDir.path}.imported');

  static Directory _backupSchemasDir(Directory schemasDir) =>
      Directory('${schemasDir.path}.bak');

  static const _sideSuffixes = ['', '-wal', '-shm', '-journal'];

  /// 「新库已换入、主密钥尚未处理」的标记，跨启动保留，
  /// 防止安全存储临时失败后把待生效密钥误当作废弃数据删除。
  static File _appliedMarker(File dbFile) =>
      File('${dbFile.path}.import-applied');

  /// 暂存库仍在等待换入。
  static bool hasStagedImport(File dbFile) =>
      File('${dbFile.path}.imported').existsSync();

  /// 新库已换入，但主密钥还没处理完。
  static bool isImportUnfinished(File dbFile) =>
      !hasStagedImport(dbFile) && _appliedMarker(dbFile).existsSync();

  /// 主密钥处理完毕后清除标记。
  static Future<void> finishImport(File dbFile) async {
    final marker = _appliedMarker(dbFile);
    if (marker.existsSync()) await marker.delete();
  }

  /// 启动入口调用（main.dart，打开数据库前）：存在待换入的 app.db.imported 时，
  /// 先把当前库连同 WAL/SHM 改名为 `app.db.bak*`（保留导入前及导入后未重启期间的写入），
  /// 再换入新库；暂存的 schemas 同样换入并保留 `schemas.bak`。返回是否发生了替换。
  static Future<bool> applyPendingImport(
    File dbFile, {
    Directory? schemasDir,
  }) async {
    final staged = File('${dbFile.path}.imported');
    if (!staged.existsSync()) return false;
    // 当前库不在，说明上次换入中途退出，.bak 就是用户原库，不能删。
    if (dbFile.existsSync()) {
      for (final suffix in _sideSuffixes) {
        final old = File('${dbFile.path}.bak$suffix');
        if (old.existsSync()) await old.delete();
      }
    }
    final moved = <String>[];
    try {
      for (final suffix in _sideSuffixes) {
        final current = File('${dbFile.path}$suffix');
        if (current.existsSync()) {
          await current.rename('${dbFile.path}.bak$suffix');
          moved.add(suffix);
        }
      }
      await _appliedMarker(dbFile).writeAsString('', flush: true);
      await staged.rename(dbFile.path);
    } catch (_) {
      // 换入失败：把原库放回，否则随后会新建一个空库。
      for (final suffix in moved) {
        await File('${dbFile.path}.bak$suffix').rename('${dbFile.path}$suffix');
      }
      rethrow;
    }

    if (schemasDir != null) {
      final stagedSchemas = _stagedSchemasDir(schemasDir);
      if (stagedSchemas.existsSync()) {
        final backup = _backupSchemasDir(schemasDir);
        if (backup.existsSync()) await backup.delete(recursive: true);
        if (schemasDir.existsSync()) await schemasDir.rename(backup.path);
        await stagedSchemas.rename(schemasDir.path);
      }
    }
    return true;
  }

  /// 换入的新库打开失败时回滚到 `app.db.bak`（及 `schemas.bak`）。
  static Future<void> rollbackImport(
    File dbFile, {
    Directory? schemasDir,
  }) async {
    await finishImport(dbFile);
    if (!File('${dbFile.path}.bak').existsSync()) return;
    for (final suffix in _sideSuffixes) {
      final current = File('${dbFile.path}$suffix');
      if (current.existsSync()) await current.delete();
    }
    for (final suffix in _sideSuffixes) {
      final backup = File('${dbFile.path}.bak$suffix');
      if (backup.existsSync()) await backup.rename('${dbFile.path}$suffix');
    }
    if (schemasDir != null) {
      final backup = _backupSchemasDir(schemasDir);
      if (backup.existsSync()) {
        if (schemasDir.existsSync()) await schemasDir.delete(recursive: true);
        await backup.rename(schemasDir.path);
      }
    }
  }
}

File _uniqueFile(Directory dir, String base, String ext) {
  var candidate = File(p.join(dir.path, '$base$ext'));
  var n = 2;
  while (candidate.existsSync() ||
      File('${candidate.path}.part').existsSync()) {
    candidate = File(p.join(dir.path, '$base-$n$ext'));
    n++;
  }
  return candidate;
}

ArchiveFile _entryFromFile(File file, String name) {
  final bytes = file.readAsBytesSync();
  return ArchiveFile.bytes(name, bytes);
}

String _timestamp() {
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${now.year}${two(now.month)}${two(now.day)}-'
      '${two(now.hour)}${two(now.minute)}${two(now.second)}';
}
