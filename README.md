# StudyFlow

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
| 应用 ID | `com.example.studyflow`（占位，发布前随项目命名替换） |
| 平台工程 | Android、iOS、Windows、macOS、Linux。没有 Web |

这次初始化没有引入 `ditto_live` 和 `flutter_local_notifications`，也没有实现目标、任务、卡片或同步。界面是可运行的外壳：自适应导航、浅色 / 深色 / 跟随系统，以及一个固定的「本机运行正常」状态。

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
├── app/            启动、路由、主题、外壳
├── application/    用例与应用服务。现在只有同步状态
├── core/           预留：结果、时间、ID、平台能力
├── data/           预留。Ditto 只能进入 data/ditto
├── domain/         预留。不得依赖 Flutter UI
├── features/       今日、计划、复习、知识库、统计、设置
└── platform/       预留。通知插件只能进入 platform/notifications
```

带 `.gitkeep` 的目录是架构预留，还没有实现。

## 分层约束

测试 `test/unit/architecture/layer_boundaries_test.dart` 固定了三条边界：

- `package:ditto_live/` 只能出现在 `lib/data/ditto/`。
- `package:flutter_local_notifications/` 只能出现在 `lib/platform/notifications/`。
- `lib/domain/` 不能 import `package:flutter/`、`package:material_ui/`、`package:cupertino_ui/` 或 `dart:ui`。

页面不直接调用同步 SDK 或系统通知。同步状态通过 `syncStatusProvider` 读取。

## 平台验证

| 平台 | 工程 | 构建与启动 |
|---|---|---|
| Android | 已生成 | 未验证 |
| iOS | 已生成 | 未验证 |
| Windows | 已生成 | 未验证 |
| macOS | 已生成 | 未验证 |
| Linux | 已生成 | 未验证 |

本机已经跑过的是 `dart format`、`flutter analyze` 和 `flutter test`。五个平台都还没有编译。生成工程不等于 POC-01 通过。

## 这次明确不做

Ditto 初始化、通知插件、领域实体、仓储、复习算法、备份导出、应用图标、CI，以及 Web。
