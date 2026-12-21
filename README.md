# StudyFlow

[![CI](https://github.com/lincanyitse/StudyFlow/actions/workflows/ci.yml/badge.svg)](https://github.com/lincanyitse/StudyFlow/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/lincanyitse/StudyFlow?display_name=tag)](https://github.com/lincanyitse/StudyFlow/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

离线优先的个人学习工具。学习计划、提醒、学习记录、知识卡片和间隔复习都先写在本机；设备之间在能够连通时再做 P2P 同步。不要求云端账号。

产品与设计基线在 [docs/README.md](docs/README.md)。当前文档版本是 0.1.0，还在 Phase 0，不是已经冻结的实施规格。

## 当前工程基线

| 项 | 值 |
|---|---|
| Flutter | 3.50.3 stable |
| Dart | 3.14.3 |
| 状态与路由 | flutter_riverpod 3.5、go_router 18.2 |
| UI 库 | material_ui、cupertino_ui（Flutter 3.47 起 Material / Cupertino 从 framework 库拆出） |
| 包名 | `studyflow` |
| 当前版本 | `0.1.0+1`（见 `pubspec.yaml`；推送 `v*` 标签触发 GitHub Release） |
| 应用 ID | `cn.lincanyitse.studyflow`（Android / iOS / macOS / Linux 统一） |
| 平台工程 | Android、iOS、Windows、macOS、Linux。没有 Web |

这次引入了 `flutter_local_notifications`（Windows / Android 系统通知）、`tray_manager 0.5.2` 与 `window_manager 0.5.1`（Windows 托盘与关窗最小化），以及 `file_picker`（系统文件选择，用于计划导入与备份恢复；Windows 端为纯 Dart FFI 实现）。没有引入 `ditto_live`、`path_provider` 或 `share_plus`。在 Windows 上增删原生插件后，若未开启系统「开发人员模式」，需在管理员终端执行一次 `flutter pub get` 创建插件符号链接（或用目录联接 `New-Item -ItemType Junction` 指向 Pub 缓存）。

学习数据写在本机 JSON 快照里。Windows 目录是 `%LOCALAPPDATA%\StudyFlow`，也可用环境变量 `STUDYFLOW_DATA_DIR` 指定。主题、提醒总开关和 deviceId 存在同目录的 `settings.json`，不进快照、备份或同步。主文件读失败时依次尝试完整的 `.tmp` 和 `.bak`；都读不出时不改文件，并进入单独的错误页。

今日、计划（列表 / 本周日历）、复习、知识库和设置已经接到这些数据，统计仍是占位。计划页与 Windows 伴侣端支持「导入计划」：选择 `.md` / `.csv` / `.zip` 文件或粘贴文本，按文件内的 Day / 日期、时长、提醒时间生成目标、任务与单次提醒，规则见 [docs/docs/12-plan-import-spec.md](docs/docs/12-plan-import-spec.md)；可用 `scripts/package_plan.ps1` / `.sh` 把计划文件夹封装成 zip，示例模板在 `templates/plans/`。提醒由 `ReminderCoordinator` 统一排程：应用运行时弹出提醒条；Windows 通过 Toast 通知、Android 通过 `inexactAllowWhileIdle`（免精确闹钟权限）在后台送达，未授权或被拒绝时回退为应用内提醒。Windows 启动后是小窗口伴侣端（日历 / 提醒 / 设置），点关闭按钮最小化到右下角托盘，从托盘菜单「退出 StudyFlow」才会结束进程。同步状态固定为「本机运行正常」。备份导出写到数据目录的 `backups/`，「从备份恢复」通过系统文件选择器读取 zip。Android 自动备份和 iOS 设备备份仍使用系统默认，应用数据是沙盒内的明文文件。

## 本机命令

Flutter SDK 装在 `C:\Users\lincy\Softwares\flutter`，没有写入系统 PATH。Git Bash 里先执行：

```bash
export PATH="/c/Users/lincy/Softwares/flutter/bin:$PATH"
```

PowerShell：

```powershell
$env:PATH = "C:\Users\lincy\Softwares\flutter\bin;" + $env:PATH
```

常用命令：

```bash
dart format .
flutter analyze
flutter test
```

`flutter run` 需要对应平台的工具链。这台 Windows 机器目前没有 Visual Studio C++ 工作负载，也没有 Android SDK，因此还不能编译 Windows 或 Android 包。

## 目录

```text
lib/
├── app/            启动、路由、主题、外壳、依赖注入
├── application/    用例、读模型（含周日历）、提醒协调器/排程、同步接缝
├── core/           结果、时间、ID、JSON、平台能力表
├── data/           仓储、内存实现、投影、备份。Ditto 只能进入 data/ditto
├── domain/         实体、复习算法。不依赖 Flutter
├── features/       今日、计划（含周日历）、复习、知识库、设置、Windows 伴侣窗口。统计仍是占位
└── platform/       本机备份目录、系统通知（notifications）、Windows 托盘（tray）
```

带 `.gitkeep` 的目录还没有实现，主要是 Ditto 适配器。

## 分层约束

测试 `test/unit/architecture/layer_boundaries_test.dart` 固定这些边界：

- `package:ditto_live/` 只能出现在 `lib/data/ditto/`。
- `package:flutter_local_notifications/` 只能出现在 `lib/platform/notifications/`。
- `package:tray_manager/` 与 `package:window_manager/` 只能出现在 `lib/platform/tray/`。
- `package:file_picker/` 只能出现在 `lib/platform/backup/`。
- `lib/core/`、`lib/domain/`、`lib/application/`、`lib/data/`（`data/ditto` 除外）不能依赖 Flutter、Riverpod、go_router、`lib/app`、`lib/features` 或 `lib/platform`。

页面不直接调用同步 SDK 或系统通知。同步状态通过 `syncStatusProvider` 读取，提醒通过 `ReminderCoordinator` 调度，计划导入在 `lib/domain/plans/plan_import.dart` 纯 Dart 解析后走 `PlanImporter` → `StudyActions`。`flutter test` 里的界面测试改用内存仓储与进程内提醒调度器，不写 `%LOCALAPPDATA%`。

另外两条 import 边界已经写进同一个测试，当前还没有对应依赖：

- `package:path_provider/` 只能出现在 `lib/app/bootstrap/`。
- `package:share_plus/` 只能出现在 `lib/platform/backup/`。

## 平台验证

| 平台 | 工程 | 构建与启动 |
|---|---|---|
| Android | 已生成 | GitHub Actions 正式签名 AAB + 分架构 APK 通过；Pixel 7 真机安装验证 |
| iOS | 已生成 | GitHub Actions 未签名编译通过；未在模拟器或真机运行 |
| Windows | 已生成 | GitHub Actions `windows-latest` 编译；本机 Windows 11（175% DPI）已验证启动、托盘驻留与退出 |
| macOS | 已生成 | 未验证 |
| Linux | 已生成 | 未验证 |

本机已经跑过的是 `dart format`、`flutter analyze` 和 `flutter test`（91 项）。生成工程不等于 POC-01 通过。

## 持续集成与打包

`.github/workflows/ci.yml` 在推送到 `main`、向 `main` 发起 PR、推送 `v*` 标签或手动触发时运行，拆成五个任务：

1. `quality`（`ubuntu-latest`）：固定 Flutter 3.50.3 stable，依次执行 `flutter pub get`、`dart format --output=none --set-exit-if-changed .`、`flutter analyze`、`flutter test`。
2. `android`（`ubuntu-latest`，依赖 `quality` 通过）：使用 Temurin JDK 17 与 Flutter 3.50.3 构建正式包，上传两个产物（均保留 14 天）：
   - `studyflow-android-aab`（`app-release.aab`）：上传 Google Play / 支持 AAB 的分发渠道，商店按设备自动下发对应拆分。
   - `studyflow-android-apks`：按 ABI 拆分的侧载安装包（`app-arm64-v8a-release.apk`、`app-armeabi-v7a-release.apk`、`app-x86_64-release.apk`）。现代手机/平板选 `arm64-v8a`，老旧 32 位 ARM 设备选 `armeabi-v7a`，64 位 Intel/AMD 设备与模拟器选 `x86_64`（Flutter release 不支持 32 位 `x86`）。
3. `ios`（`macos-latest`，依赖 `quality` 通过）：执行 `flutter build ios --release --no-codesign`，用 `ditto` 将 `build/ios/iphoneos/Runner.app` 打包为 `studyflow-ios-unsigned.zip` 上传。该产物未签名，只能用于编译验证，不能安装到真机或上传 App Store Connect；正式分发需要另行配置 Apple 开发者证书与描述文件。
4. `windows`（`windows-latest`，依赖 `quality` 通过）：执行 `flutter build windows --release`，将 `build/windows/x64/runner/Release/` 打包为 `studyflow-windows-x64.zip` 上传（已用 `/MT` 静态链接 MSVC 运行库，无需安装 Visual C++ Redistributable）。解压后运行其中的 `studyflow.exe` 即可使用（需保留同目录的 DLL 与 `data/`，不要只单独拷贝 exe）。
5. `release`（`ubuntu-latest`，依赖 `quality` 与 `android` 通过，仅在推送 `v*` 标签时运行）：校验标签版本与 `pubspec.yaml` 一致后，自动创建 GitHub Release 并附上 AAB 与三个分架构 APK，同时生成自动发布说明。

**Android 系统兼容范围**：`minSdk 24`（Android 7.0）至 `targetSdk 36`（Android 16），`compileSdk 37`（`flutter_local_notifications` 与 `androidx.core 1.19` 要求，已启用 `desugar_jdk_libs:2.1.4` 核心库脱糖），NDK `28.2.13676358`（支持 Android 15+ 的 16 KB 内存页大小）。

### 配置 Android 正式签名

私钥与密码不会提交到仓库（`*.jks`、`*.keystore`、`key.properties` 均已在 `.gitignore` 中忽略）：

1. 在装有 JDK 17+（或 Android Studio）的机器上运行一次生成脚本（二选一）：
   ```powershell
   # Windows PowerShell
   powershell -ExecutionPolicy Bypass -File .\scripts\generate_upload_key.ps1
   ```
   ```bash
   # macOS / Linux / Git Bash
   ./scripts/generate_upload_key.sh
   ```
   脚本会自动按 `JAVA_HOME` → `flutter config --jdk-dir` → 常见 JDK / Android Studio 安装目录查找 `keytool`，无需手动配置环境变量。随后交互式生成 `android/upload-keystore.jks`（别名 `upload`）和 `android/key.properties`，并把 Base64 写到系统临时目录（Windows 上同时复制到剪贴板）。**请立即离线备份 `.jks` 文件与密码**，丢失后将无法以同一签名更新已发布的应用。
2. 在 GitHub 仓库 **Settings → Secrets and variables → Actions** 添加 4 个 Secrets：
   - `ANDROID_KEYSTORE_BASE64`：`.jks` 的 Base64 内容
   - `ANDROID_KEYSTORE_PASSWORD`：密钥库密码
   - `ANDROID_KEY_ALIAS`：`upload`
   - `ANDROID_KEY_PASSWORD`：密钥密码
3. 推送后 CI 会自动解码密钥并构建正式签名包，同时用 `apksigner` 校验证书、拒绝 debug 签名。未配置 Secrets 时（例如外部 PR）CI 仍会构建成功，但输出警告并回退为 debug 签名，不能当作正式发布包。

### 发布 GitHub Release

1. 修改 `pubspec.yaml` 的 `version`（例如 `0.1.0+2` 发布 `0.1.0` 的第 2 个构建，或 `0.2.0+1` 发布新版本）。
2. 提交并推送 `main` 后，创建与 `versionName` 对应的标签并推送（也支持 `v0.1.0+2` 这种带构建号的标签）：
   ```bash
   git tag v0.1.0
   git push origin v0.1.0
   ```
3. CI 会先跑完质量门禁与正式签名构建；若标签未配置正式签名 Secrets，或标签版本与 `pubspec.yaml` 不一致，会直接失败，不会发布 debug 签名的安装包。

## 这次明确不做

Ditto 初始化与 P2P 同步、应用图标重绘、iOS 正式签名与各应用商店上架、macOS / Linux 托盘，以及 Web。统计图表、自动时区、番茄钟、Markdown / 媒体卡片和卡片导入也不在这次。真机强杀后的持久化、Android 端系统通知后台送达与计划文件导入，以及系统分享（`share_plus`），仍待真机验证。

## 许可证

本项目以 [MIT License](LICENSE) 开源，Copyright (c) 2026 lincanyitse。未来若接入 Ditto SDK 实现 P2P 同步，Ditto 自身的 SDK 授权与分发条款需另行确认（见 `docs/docs/11-risks-decisions.md` R-01 / R-11）。
