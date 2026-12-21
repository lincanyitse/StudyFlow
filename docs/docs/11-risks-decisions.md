# 11 · 风险与待决策事项

## 1. 风险登记

| ID | 风险 | 影响 | 应对 | 状态 |
|---|---|---|---|---|
| R-01 | Ditto P2P 授权与成本不适合个人/开源/商业分发 | 可能导致核心技术不可用 | 先取得书面授权结论；保留 Repository 抽象与导出格式 | 待确认 |
| R-02 | 部分 OS 组合无法使用预期 P2P 传输 | 同步体验不一致 | 设备矩阵 PoC；定义兼容组合 | 待验证 |
| R-03 | pub.dev 元数据与官方 SDK 支持公告不一致 | 依赖选择判断错误 | 以官方 4.13 发布说明和实际构建为准，固定 SDK 版本 | 已发现 |
| R-04 | Linux 插件无系统定时通知队列 | Linux 后台提醒弱于其他平台 | MVP 限定应用运行时提醒；P1 原生系统定时器 | 已确认插件限制 |
| R-05 | Android OEM 限制后台任务/精确闹钟 | 部分手机漏提醒 | 权限指引、真机测试、用户可查看状态 | 已知平台风险 |
| R-06 | iOS pending 通知限制 | 长期日程不能无限预注册 | 滚动窗口排程，保留系统通知名额 | 已知平台限制 |
| R-07 | 并发编辑导致用户内容覆盖 | 学习数据丢失 | 事件追加、冲突副本、冲突 PoC | 待验证 |
| R-08 | 用户丢失设备且没有其他副本 | 数据永久丢失 | 提供本地备份与导出，提醒用户保存备份 | 产品风险 |
| R-09 | 五个平台 QA 成本偏高 | 迭代速度下降 | 先定义支持平台与设备矩阵，关键组合优先 | 项目风险 |
| R-10 | 通知跨设备同步导致多个设备同时响铃 | 提醒打扰 | 每设备独立提醒开关与设备级偏好 | 设计已规避 |
| R-11 | Ditto 离线授权令牌通常只发给有生产协议的客户，Shared Key 无法撤销单个设备 | 无云端 P2P 可能不可用，也和 FR-045、D-03 冲突 | 先取得书面授权；公共层不依赖 Ditto，授权失败时可以改走备份或自研同步 | 待确认 |
| R-12 | Flutter 3.50 的 Android 模板版本高于 Ditto 文档支持的组合，且 macOS 只支持 ARM64 | POC-01 构建可能失败或只覆盖部分设备 | PoC 时核对 Gradle/Kotlin/NDK，并按 ARM64 验收 macOS | 待验证 |

## 2. 待决策清单

| 决策 ID | 问题 | 建议默认值 | 冻结时机 |
|---|---|---|---|
| D-01 | 是否保留 StudyFlow 名称 | 暂用，发布前检索商标/域名 | 对外发布前 |
| D-02 | Ditto P2P 是否作为正式依赖 | PoC 与授权通过后确定 | Phase 0 |
| D-03 | 是否提供本地设备配对 UI | 首期至少显示同步状态；配对方式待验证 | Phase 0 |
| D-04 | 复习算法 | 简化 SM-2-inspired，算法版本化 | MVP 开始前 |
| D-05 | Linux 关闭应用后的定时提醒 | 不承诺；后续 systemd user timer | MVP PRD 冻结前 |
| D-06 | 备份加密 | 先明确威胁模型；至少提供普通备份，密码加密可列 P1 | MVP 开始前 |
| D-07 | 状态管理方案 | Riverpod 候选，不提前锁定 | 工程启动时 |
| D-08 | 数据冲突策略 | 事件追加 + 冲突副本，基于 Ditto 实测 | PoC 后 |

## 3. 架构边界

- Ditto 负责本地数据和 P2P 同步，不负责学习业务规则。
- 通知调度由每台设备本地负责，不通过同步机制触发其他设备的系统通知。
- Flutter 页面不直接耦合 Ditto SDK 或系统通知插件。
- 不引入服务器，除非有明确需求、用户主动启用且数据流得到说明。
- 不对五个平台承诺完全一致的后台能力。

## 4. 相关外部资料

- Ditto Flutter Windows 4.13 公告：<https://www.ditto.com/blog/ditto-4-13-roundup-windows-support-optimized-queries-and-smarter-reconnection>
- Ditto 开发者资料：<https://resources.ditto.live/developers>
- Ditto 许可条款：<https://www.ditto.com/legal/supplemental/license>
- Flutter 平台支持：<https://docs.flutter.dev/reference/supported-platforms>
- 本地通知插件限制：<https://pub.dev/packages/flutter_local_notifications>

## 5. 决策日志

| 日期 | 决策 | 理由 | 结果 |
|---|---|---|---|
| 2026-12-18 | 首期以 Flutter + Ditto 为候选基线 | 跨平台与离线 P2P 目标匹配，Ditto 4.13 已宣布 Flutter Windows 支持 | 等待 PoC 与授权确认 |
| 2026-12-18 | Web 不纳入首期 | 优先保障原生端离线与系统通知 | 暂缓 |
| 2026-12-18 | Linux 后台定时提醒不列为 MVP 保证 | 当前通知插件文档明确不支持 scheduled/pending notifications | 接受平台差异 |
| 2026-12-18 | D-07 冻结为 flutter_riverpod 3.5.0 与 go_router 18.2.1 | 工程启动时需要选定状态管理与路由。两者覆盖五个目标平台，且不带原生插件 | 已采用 |
| 2026-12-18 | 初始化工程基线：Flutter 3.50.3 / Dart 3.14.3，包名 studyflow，应用 ID `com.example.studyflow` | 与技术基线一致。应用 ID 只是占位，随 D-01 在对外发布前替换。Flutter 3.47 起 `package:flutter/material.dart` 已弃用，Material 改用 material_ui 1.14，Cupertino 本地化改用 cupertino_ui | 已生成五平台工程。本机只验证了 format、analyze、test |
| 2026-12-18 | 本次不引入 ditto_live 与 flutter_local_notifications | R-01 授权尚未书面确认，D-02 要等 PoC。分层测试已限制二者的 import 位置。R-03 补充观察：pub.dev 上 ditto_live 5.3.0 已列出五个平台，但许可证显示 unknown，仍以实际构建和书面授权为准 | 留给 POC-01 与 POC-08 |
| 2026-12-18 | 亮色 Token 保持文档 05 的原值；若干组合低于 WCAG AA，界面避开这些组合 | text-secondary 在 surface-muted 上约 4.28:1，在 brand-soft 上约 4.10:1；brand 在 brand-soft 上约 4.11:1；danger 作为文字在白底上约 4.40:1；白字在 accent 上约 2.42:1；白字在 danger 上约 4.40:1。暗色板文档没有定义，暂用原型色，accent 与 danger 另取了在暗底上达到 AA 的值 | 色值未改。暗色 Token 标记为临时 |
| 2026-12-19 | 先实现平台无关的公共层，界面形态按平台分开 | iOS 与 Android 共用界面。Windows 只有设置窗口和右下角托盘菜单。macOS、Linux 的形态还没定。03 §5 和 05 §6 的桌面侧栏要在做桌面壳之前改 | 公共层已实现。界面仍是初始化外壳 |
| 2026-12-19 | 冻结 D-04 为 sm2-inspired-v1，并记下事件、合并和备份的参考规则 | 初始 ease 2.5，范围 1.3 到 3.0。忘记次日且 ease 减 0.20；困难间隔乘 1.2 且 ease 减 0.15；记得按 1 天、6 天、再乘 ease；轻松在记得的间隔上再乘 1.3 且 ease 加 0.15。撤销完成用 task_reopened 和可选的 correctsEventId。文档按 (updatedAt, updatedByDeviceId) 取较新者，这只是内存参考实现，D-08 仍等 PoC。备份按 07 §9，明文，encrypted 固定为 false，不含应用设置 | 参数和规则已写进代码与测试 |
| 2026-12-19 | PoC 编号以 10 为准 | 02 §2 和 10 的 POC 编号不一致。后续记录和验收都引用 10 | 02 §2 已改成 POC-01 到 POC-10 |
| 2026-12-19 | 本地持久化先用 JSON 快照，不再留给 POC-02 才落盘 | Ditto 之前需要重启后还在的数据。快照是过渡仓储，Ditto 之后作为另一种实现接入。写操作的 Future 在串行落盘后才完成 | 已实现 `FileStudyRepository`。真机强杀仍未验证，POC-02 的通过标准还没满足 |
| 2026-12-19 | 移动端先做 iOS / Android 共用界面 | 今日、计划、复习、知识库和设置按手机宽度实现。统计仍是占位。Windows 仍是以后的设置窗口加托盘，macOS / Linux 未定 | 界面已接到公共层。五个平台都还没编译 |
| 2026-12-19 | `path_provider`、`share_plus`、`file_picker` 等开发者模式开启后再加 | 本机 `AllowDevelopmentWithoutDevLicense` 仍不存在，Flutter 为这三个插件创建符号链接时 `flutter pub get` 会失败 | 插件没有加入。备份导出写到数据目录里的 `backups/`，系统文件选择还没有接入 |
| 2026-12-19 | 不改系统级备份的默认行为 | Android 自动备份和 iOS 设备备份会带走应用数据目录。首期数据是沙盒里的明文文件 | 未设置 `allowBackup=false`。隐私说明需写明这一点 |
| 2026-12-20 | 先加 CI 质量门禁与未签名 / debug 签名打包 | 本机没有 Android SDK 和 macOS/Xcode，把 format、analyze、test 与 Android / iOS release 编译放到 GitHub Actions。Android release 暂用 debug 签名，iOS 用 `--no-codesign` 只验证编译；`flutter build ipa --no-codesign` 会跳过 IPA 生成，所以改用 `flutter build ios --release --no-codesign` 并压缩 `Runner.app` | 已添加 `.github/workflows/ci.yml`（Flutter 3.50.3、JDK 17）。正式签名与商店发布留待后续；仓库推送远端后运行验证 |
| 2026-12-20 | 正式包名定为 `cn.lincanyitse.studyflow`，Android 接入 Upload Key 签名与多架构打包 | `com.example.*` 无法在 Google Play 上架；Android `applicationId` 不允许连字符，故统一为 `cn.lincanyitse.studyflow`（iOS / macOS / Linux 同步，Windows 版权信息去掉 `com.example`）。私钥不入库：本机用 `scripts/generate_upload_key.*` 生成 `upload-keystore.jks` 与 `key.properties`，CI 从 GitHub Secrets 解码并用 `apksigner` 拒绝 debug 证书。产物拆为商店用 AAB 与侧载用分架构 APK（`arm64-v8a`、`armeabi-v7a`、`x86_64`；Flutter release 不支持 32 位 x86），系统范围保持 API 24～36（Android 7.0～16，NDK 28.2 支持 16 KB 页大小） | 包名与 CI 已更新。本机无 JDK / Android SDK，签名编译在 Actions 验证；未配置 Secrets 的 PR 回退 debug 签名并输出警告。旧 debug 包无法覆盖升级，Phase 0 未发布不做数据迁移 |
| 2026-12-20 | 采用 MIT License 开源，CI 支持 `v*` 标签自动发布 GitHub Release | 项目定位为个人工具 / 可开源候选，MIT 宽松且与后续商业化或 Ditto 授权冲突最小（版权人 lincanyitse；Ditto SDK 自身条款仍按 R-01 / R-11 单独确认）。README 增加 CI、Release 版本与 License 徽章。标签发布前强制校验正式签名与 `pubspec.yaml` 版本一致，避免把 debug 签名包或不匹配版本发到 Releases | 已添加 `LICENSE`、README 徽章与 `release` job（`contents: write` 仅限该 job） |
| 2026-12-20 | 先做公共提醒与周日历，再做 Windows 托盘 + 小窗口伴侣端 | iOS 签名暂缓。公共层新增 `ReminderCoordinator`（快照与总开关变更自动重排，应用内提醒条兜底）和 `buildWeekAgenda`，手机计划页与 Windows 共用同一周日历。Windows 按既定决策只做 420×680 小窗口（日历/提醒/设置）+ 托盘，关闭按钮最小化到托盘。`tray_manager 0.5.2` / `window_manager 0.5.1` 不带 `cnativeapi` C++ 编译钩子，本机无 Visual Studio 也能跑 `flutter test`；`flutter_local_notifications 23.2.0` 在 Windows 配置固定 `groupName` 支持未打包应用取消通知，Android 用 `inexactAllowWhileIdle` 避免 Google Play 精确闹钟权限限制，并将 `compileSdk` 升至 37、启用 `desugar_jdk_libs:2.1.4`（`minSdk 24` 与 `targetSdk 36` 不变）。未开开发人员模式时，增删原生插件需在管理员终端跑一次 `flutter pub get`。Windows 端用 `CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded` 静态链接 CRT，避免未装 VC++ Redistributable 的机器在 `wWinMain` 前报 `0xc0000135` 卡住 | 已实现并通过 72 项测试；CI 新增 `windows` job 产出单层 `studyflow-windows-x64.zip`。本机运行与系统 Toast 实测待下载验证 |
| 2026-12-21 | 定义计划导入规范 v1（Markdown / CSV / ZIP），并落地双端公共导入 | 用户已有「14 天商务沟通训练」文件夹（含 `.md` 计划与 `.csv` 打卡表），希望直接在 Android 与 Windows 导入。`LearningGoal` / `StudyTask` 现有字段足够，不改 schema：在 `lib/domain/plans/plan_import.dart` 纯 Dart 解析三种格式（排期与提醒按文件字段，预览页整体平移开始日期；ZIP 参考文档追加到目标描述，拒绝 Zip-Slip / 符号链接 / 嵌套包），经 `PlanImporter` 复用 `StudyActions` 落盘。引入 `file_picker 13.6.3`（Windows 为 `windows_file_picker` 纯 Dart FFI，无 C++ 编译；本机用免管理员目录联接 Junction 补齐 `.plugin_symlinks`），同时打通「从备份恢复」选文件。训练模板只放仓库 `templates/plans/` 与 `scripts/package_plan.*`，不打包进 APK。另修复 `main.dart` 根 `ProviderScope` 缺失、`windowManager.ensureInitialized()` 缺失导致关窗未隐藏，以及 `Win32Window` 在 PerMonitorV2 下 `GetDpiForMonitor` 返回 96 导致 175% 屏幕窗口缩半的问题 | 规范见 `docs/docs/12-plan-import-spec.md`；91 项测试通过，Windows 11（175% DPI）本机验证渲染与托盘正常，Android 真机导入待 CI 出包验证 |
