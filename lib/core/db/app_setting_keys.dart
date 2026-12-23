/// app_settings 表 key 常量。值一律为字符串，数值/布尔由上层转换。
abstract final class AppSettingKeys {
  /// 单次任务 max_tokens 封顶（docs/02 A5）。
  /// 种子数据升级到第几版（见 AppSeeder）。
  static const seedVersion = 'seed.version';
  static const singleTaskMaxTokens = 'limits.single_task_max_tokens';

  /// 当日 input+output token 总量上限，超过则任务置 blocked。
  static const dailyMaxTokens = 'limits.daily_max_tokens';

  /// 全局默认思考强度预设 code（fast|standard|deep|custom）。
  static const defaultIntensity = 'llm.default_intensity';

  /// 资料库「极速入库模式」开关，默认关（docs/02 D2）。
  static const quickIngest = 'kb.quick_ingest';

  /// 更新检查仓库 owner/repo（docs/02 A6）。
  static const updateRepo = 'update.repo';

  /// 启动时自动检查更新，默认开。
  static const updateAutoCheck = 'update.auto_check';

  /// 旧版外观（system | light | dark），只在没有 [theme] 时读取。
  static const themeMode = 'ui.theme_mode';

  /// 主题标识（AppPalette.id）。
  static const theme = 'ui.theme';

  /// 是否播放动态画面，默认开。
  static const sceneMotion = 'ui.scene_motion';

  /// 是否用自己的图片做背景；关闭时保留 [photo]，重新打开即恢复。
  static const photoEnabled = 'ui.photo_enabled';

  /// 选中的背景图文件名（在数据目录 backgrounds/ 下）。
  static const photo = 'ui.photo';
}
