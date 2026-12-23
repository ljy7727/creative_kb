# AGENTS.md — 藏墨阁（creative_kb）

> 给接手本仓库的 AI Agent 的入口说明。**先读 `docs/04-开发与维护指南.md`**；
> 目录与数据模型看 `docs/01`，功能要求看 `docs/02`，检查命令与发版看 `docs/03`。

## 快速定位

- 产品：藏墨阁，本地优先的创作知识库（Flutter，Windows + Android，GitHub Releases 分发）。
- 入口：`lib/main.dart` → `lib/app.dart` → `lib/features/shell/app_shell.dart`（8 个一级入口）。
- 数据：`lib/core/db/`（drift，schemaVersion 3；表定义 `tables.dart`，迁移 `database.dart`）。
- AI：`lib/core/llm/`（OpenAI 兼容客户端、结构化输出、视觉 OCR、DeepSeek tools）。
- 设计系统：`lib/shared/theme.dart`；主题配色、动态画面、背景图在 `lib/shared/appearance/`（`shaders/`、`assets/scenes/` 与 `scene_catalog.g.dart` 由 `tool/build_scenes.py` 生成，图标由 `tool/build_icons.py` 生成）。
- 内置书籍：`assets/books/<dir>/book.json` + `DefaultBookSeeder.assetPaths`。
- 测试：`test/` 与 `lib/` 目录一一对应，跨模块测试在 `test/app/`。

## 硬性规则

1. 不改 `pubspec` 依赖版本策略之外的敏感配置；新增依赖用 `flutter pub add`。
2. 新增表：注册 + DAO + `schemaVersion` 递增 + `onUpgrade` 建表。
3. AI Key 只存 `flutter_secure_storage`；不要写入数据库或日志。
4. 所有 AI 调用必须记 `usage_log` 并受额度/单次上限约束。
5. URL 抓取必须校验 http/https、解析 IP 拒绝内网/环回、限制重定向与体积。
6. 提交前跑 `dart format lib test`、`flutter analyze`、`flutter test`，必须全部通过；发版走 tag `v*`：CI 出 Windows 包并建草稿，安卓包本机签名后用 `tool/publish_release.sh` 上传公开。
7. 行为变化同步更新对应文档与 `CHANGELOG.md`；`docs/00`–`03` 的条目编号被源码注释引用，只增不改。
