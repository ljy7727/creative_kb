import 'dart:io';

import 'package:creative_kb/core/db/app_setting_keys.dart';
import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/seed/app_seeder.dart';
import 'package:creative_kb/core/seed/intensity_seed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() async {
    await db.close();
  });

  Future<Directory> tempAppDir() async {
    final dir = await Directory.systemTemp.createTemp('creative_kb_db_seed');
    addTearDown(() => dir.delete(recursive: true));
    return dir;
  }

  test('AppSeeder.run 落盘 schema 文件并写入 思考强度预设，幂等', () async {
    final appDir = await tempAppDir();
    final seeder = AppSeeder(db, appDirResolver: () async => appDir);

    await seeder.run();
    final presets = await db.intensityPresetsDao.getAll();
    expect(presets, hasLength(5));
    expect(presets.map((p) => p.code).toSet(), {
      'fast',
      'standard',
      'deep',
      'max',
      'custom',
    });
    expect(presets.every((p) => p.isBuiltin), isTrue);
    expect(Directory('${appDir.path}/schemas').listSync(), hasLength(4));

    // 幂等：再次执行不重复写入。
    await seeder.run();
    expect(await db.intensityPresetsDao.getAll(), hasLength(5));
    expect(Directory('${appDir.path}/schemas').listSync(), hasLength(4));
  });

  test('AppSeeder.run 写入默认设置项', () async {
    await AppSeeder(db, appDirResolver: () async => (await tempAppDir())).run();

    expect(
      await db.appSettingsDao.get(AppSettingKeys.defaultIntensity),
      'standard',
    );
    expect(await db.appSettingsDao.get(AppSettingKeys.quickIngest), 'false');
    expect(
      await db.appSettingsDao.get(AppSettingKeys.updateRepo),
      'ljy7727/creative_kb',
    );
    expect(
      int.parse(
        await db.appSettingsDao.get(AppSettingKeys.singleTaskMaxTokens) ?? '0',
      ),
      greaterThan(0),
    );
    expect(
      int.parse(
        await db.appSettingsDao.get(AppSettingKeys.dailyMaxTokens) ?? '0',
      ),
      greaterThan(0),
    );
  });

  test('旧版预设升级为思考强度，用户改过的保留，且只升级一次', () async {
    for (final MapEntry(:key, :value) in IntensitySeed.legacyParams.entries) {
      await db.intensityPresetsDao.insertIfAbsent(
        code: key,
        name: '旧$key',
        paramsJson: key == 'custom' ? '{"maxTokens":999}' : value,
      );
    }
    await db.appSettingsDao.set(AppSettingKeys.singleTaskMaxTokens, '8192');
    final dir = await tempAppDir();
    final seeder = AppSeeder(db, appDirResolver: () async => dir);
    await seeder.run();

    final deep = (await db.intensityPresetsDao.byCode('deep'))!;
    expect(deep.name, '高');
    expect(deep.params, contains('"reasoning_effort":"high"'));
    final custom = (await db.intensityPresetsDao.byCode('custom'))!;
    expect(custom.params, '{"maxTokens":999}');
    expect(await db.intensityPresetsDao.byCode('max'), isNotNull);
    expect(
      await db.appSettingsDao.get(AppSettingKeys.singleTaskMaxTokens),
      '65536',
    );

    // 之后用户再改回 8192，不会被重新升级。
    await db.appSettingsDao.set(AppSettingKeys.singleTaskMaxTokens, '8192');
    await seeder.run();
    expect(
      await db.appSettingsDao.get(AppSettingKeys.singleTaskMaxTokens),
      '8192',
    );
  });

  test('insertIfAbsent 不覆盖已有预设；updateParams 可改参数', () async {
    await db.intensityPresetsDao.insertIfAbsent(
      code: 'standard',
      name: '标准',
      paramsJson: '{"temperature":0.7,"maxTokens":4096}',
      isBuiltin: true,
    );
    await db.intensityPresetsDao.insertIfAbsent(
      code: 'standard',
      name: '另存一份',
      paramsJson: '{}',
      isBuiltin: true,
    );
    final presets = await db.intensityPresetsDao.getAll();
    expect(presets, hasLength(1));
    expect(presets.single.name, '标准');

    await db.intensityPresetsDao.updateParams(
      'standard',
      '{"temperature":0.9}',
    );
    expect(
      (await db.intensityPresetsDao.byCode('standard'))!.params,
      '{"temperature":0.9}',
    );
  });
}
