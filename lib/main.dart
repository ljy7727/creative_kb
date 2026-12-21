import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/crypto/secret_box.dart';
import 'core/db/database.dart';
import 'core/db/database_provider.dart';
import 'core/seed/app_data_dir.dart';
import 'core/seed/app_seeder.dart';
import 'core/storage/secure_keys.dart';
import 'features/books/services/default_book_seeder.dart';
import 'features/settings/services/backup_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows 桌面窗口：默认 1200×800，最小 900×600（docs/01）。
  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      size: Size(1200, 800),
      minimumSize: Size(900, 600),
      center: true,
      title: '创作知识库',
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  // 上次会话若有「从备份导入」暂存的库文件（app.db.imported），开库前换入；
  // 旧库保留为 app.db.bak*，新库打不开时自动回滚。
  File? dbFile;
  Directory? schemasDir;
  var importApplied = false;
  try {
    final dir = await resolveAppDataDirectory();
    dbFile = File(p.join(dir.path, 'app.db'));
    schemasDir = Directory(p.join(dir.path, 'schemas'));
    importApplied = await BackupService.applyPendingImport(
      dbFile,
      schemasDir: schemasDir,
    );
  } catch (_) {
    // 数据目录不可用或换入失败：照常启动；库已换入则仍按已导入处理。
    importApplied = dbFile != null && BackupService.isImportUnfinished(dbFile);
  }

  // 初始化数据库并执行首启种子（schemas 落盘、intensity 预设、默认设置）。
  var db = AppDatabase.open();
  try {
    await db.customSelect('SELECT 1').get();
    await AppSeeder(db).run();
  } catch (_) {
    if (!importApplied || dbFile == null) rethrow;
    // 导入的库无法打开：回滚到导入前的数据，暂存密钥一并丢弃。
    await db.close();
    await BackupService.rollbackImport(dbFile, schemasDir: schemasDir);
    importApplied = false;
    db = AppDatabase.open();
    await AppSeeder(db).run();
  }
  // 备份中携带的密码本主密钥：新库成功打开后生效，已回滚则丢弃；
  // 库仍在等待换入时原样保留，留给下次启动。
  if (dbFile != null && !BackupService.hasStagedImport(dbFile)) {
    try {
      await SecretBoxService.applyPendingKey(
        const SecureKeyStore(),
        importApplied:
            importApplied || BackupService.isImportUnfinished(dbFile),
      );
      await BackupService.finishImport(dbFile);
    } catch (_) {
      // 安全存储暂不可用：标记仍在，下次启动重试。
    }
  }
  // 内置书籍（公众号导读 + 图解）——同 builtinKey 已存在时跳过。
  await DefaultBookSeeder.run(db);

  runApp(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const CreativeKbApp(),
    ),
  );
}
