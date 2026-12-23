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
import 'features/settings/providers/appearance_provider.dart';
import 'features/settings/services/backup_service.dart';
import 'shared/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows 桌面窗口：默认 1200×800，最小 900×600（docs/01）。
  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      size: Size(1200, 800),
      minimumSize: Size(900, 600),
      center: true,
      title: '藏墨阁',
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

  final AppDatabase db;
  try {
    (db, importApplied) = await _openDatabase(
      importApplied: importApplied,
      dbFile: dbFile,
      schemasDir: schemasDir,
    );
  } catch (error) {
    // 不能留一个空白窗口：说明原因，数据文件原样保留。
    runApp(StartupFailureApp(error: error, dataFile: dbFile?.path));
    return;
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
  // 先读好外观再画第一帧，避免启动时闪一下默认主题。
  Appearance? appearance;
  try {
    appearance = await Appearance.load(db, dbFile?.parent);
  } catch (_) {
    // 读不到就用默认主题。
  }
  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        initialAppearanceProvider.overrideWithValue(appearance),
      ],
      child: const CreativeKbApp(),
    ),
  );

  // 内置书籍（公众号导读 + 图解）在界面出来后再补，列表会自动刷新；
  // 失败不影响使用，下次启动重试。
  try {
    await DefaultBookSeeder.run(db);
  } catch (error) {
    debugPrint('内置书籍写入失败：$error');
  }
}

/// 打开数据库并执行首启种子（schemas 落盘、intensity 预设、默认设置）。
/// 刚导入的库打不开时回滚到导入前的数据。
Future<(AppDatabase, bool importApplied)> _openDatabase({
  required bool importApplied,
  required File? dbFile,
  required Directory? schemasDir,
}) async {
  final db = AppDatabase.open();
  try {
    await db.customSelect('SELECT 1').get();
    await AppSeeder(db).run();
    return (db, importApplied);
  } catch (_) {
    await db.close();
    if (!importApplied || dbFile == null) rethrow;
  }
  await BackupService.rollbackImport(dbFile, schemasDir: schemasDir);
  final restored = AppDatabase.open();
  await AppSeeder(restored).run();
  return (restored, false);
}

/// 数据库打不开时的提示页。
class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({super.key, required this.error, this.dataFile});

  final Object error;
  final String? dataFile;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '藏墨阁',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.gutter),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppTheme.panelGap,
                children: [
                  Text(
                    '打不开数据文件',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text('数据文件还在原处，没有删除。请先确认没有同时打开另一个藏墨阁，磁盘也还有空间，然后重新启动。'),
                  if (dataFile != null) SelectableText('数据文件：$dataFile'),
                  SelectableText(
                    '错误信息：$error',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
