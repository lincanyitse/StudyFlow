# 06 · 技术架构

**状态**：候选架构，等待 Phase 0 PoC。  
**核心目标**：本地优先、跨平台、低运维、不要求云服务器。

## 1. 技术基线

| 层 | 候选方案 | 说明 |
|---|---|---|
| UI | Flutter / Dart | Android、iOS、Windows、macOS、Linux |
| 本地数据与 P2P | `ditto_live`（Ditto Flutter SDK） | 统一本地数据与同步 API |
| 业务状态 | Riverpod 或 Flutter 原生状态方案 | PoC 后选定，不在企划阶段锁死 |
| 路由 | go_router 或 Flutter Router | 按实际复杂度选择 |
| 本地通知 | `flutter_local_notifications` | Linux 定时能力需补充评估 |
| 时间处理 | timezone 等 Dart 时间工具 | 明确时区、夏令时策略 |
| 数据导出 | JSON + manifest + checksum | 保持可迁移 |
| 测试 | flutter_test + integration_test | 加入真机/真桌面设备验证 |

不在当前阶段锁死具体依赖版本。开始实现时按官方兼容矩阵选稳定版本并提交 lockfile。

## 2. 平台范围

Flutter 官方部署平台包含 Android、iOS、Windows、macOS、Linux。Ditto 官方 4.13（2025-11-25）发布说明明确表示 Windows 加入 Flutter 桌面支持，现有集成无需修改代码即可将 Windows 作为目标平台；Linux 与 macOS 是此前加入的桌面目标。

重要：平台可编译不等于每条 P2P 传输路径都在所有硬件/系统组合可用。PoC 必须验证设备发现、权限、后台状态和实际同步路径。

## 3. 分层架构

```mermaid
flowchart TB
  UI[Flutter UI] --> APP[Application / Use Cases]
  APP --> DOMAIN[Domain Models & Policies]
  APP --> REPO[Repository Interfaces]
  REPO --> DITTO[Ditto Repository Adapter]
  REPO --> EXPORT[Backup / Import Adapter]
  APP --> REM[Reminder Scheduler Interface]
  REM --> NATIVE[Platform Notification Adapter]
  DITTO --> LOCAL[(Ditto Local Store)]
  LOCAL <-->|P2P / LAN / available transports| PEERS[Other trusted devices]
```

## 4. 关键模块职责

### Presentation

- 页面布局、表单、列表、状态提示。
- 不直接调用 Ditto API。
- 不直接调度平台通知。

### Application

- `CreateGoal`、`CreateTask`、`CompleteTask`、`RecordStudySession`、`ReviewFlashcard` 等用例。
- 统一处理本地保存、事件追加、提醒重排。
- 处理同步状态与用户反馈。

### Domain

- 学习目标、任务、卡片、复习算法和时间规则。
- 不依赖 Flutter Widget、Ditto SDK 或系统通知插件。

### Data

- Repository 接口与 Ditto Adapter。
- Schema 版本和迁移。
- 事件投影与查询视图。
- 备份导出/导入。

### Platform

- 通知权限、定时通知、系统托盘/后台能力。
- 每个平台有 capability provider，不假定统一能力。

## 5. 推荐工程目录

```text
studyflow/
├── android/
├── ios/
├── linux/
├── macos/
├── windows/
├── assets/
├── lib/
│   ├── app/
│   │   ├── router/
│   │   ├── theme/
│   │   └── bootstrap/
│   ├── core/
│   │   ├── result/
│   │   ├── time/
│   │   ├── ids/
│   │   └── platform_capabilities/
│   ├── domain/
│   │   ├── goals/
│   │   ├── tasks/
│   │   ├── study_events/
│   │   ├── flashcards/
│   │   ├── review/
│   │   └── reminders/
│   ├── application/
│   │   ├── use_cases/
│   │   └── services/
│   ├── data/
│   │   ├── ditto/
│   │   ├── repositories/
│   │   ├── projections/
│   │   └── backup/
│   ├── platform/
│   │   ├── notifications/
│   │   └── device_identity/
│   └── features/
│       ├── today/
│       ├── plans/
│       ├── review/
│       ├── knowledge/
│       ├── insights/
│       └── settings/
├── test/
│   ├── unit/
│   ├── integration/
│   └── contract/
├── docs/
└── README.md
```

模块按业务边界组织，初期保持单体 Flutter 工程，不拆微服务或独立同步守护进程，除非 PoC 证明有必要。

## 6. 启动流程

1. 初始化日志与本地配置。
2. 检查 schemaVersion 并执行本地迁移。
3. 初始化 Ditto SDK 与本地数据库。
4. 加载本地 profile 与设备标识。
5. 初始化通知能力并检查权限（不强制弹窗）。
6. 恢复提醒排程。
7. 启动 P2P 发现/同步（用户关闭同步时不启动）。
8. 展示本地数据，不等待连接成功。

## 7. 与 Ditto 的集成原则

- 先建立 `SyncRepository` 抽象，业务层不依赖 Ditto 查询语言。
- Ditto 是首选本地数据引擎，但导出格式必须独立于 Ditto 内部数据库格式。
- 同步开关、Peer 状态、错误原因要有 UI。
- 仅同步定义为共享的数据对象；提醒的实际系统注册记录按设备保存。
- 认证凭据不可硬编码到仓库；按 Ditto 现行文档与授权要求配置。
- 必须验证删除、重复事件、双端并发编辑和附件（首期不启用附件）行为。

## 8. 与通知系统的集成原则

定义统一接口：`scheduleOneShot`、`cancel`、`rescheduleRule`、`getCapabilities`、`requestPermission`。由平台 Adapter 处理具体差异。重复规则不假定所有平台都能直接支持；可将其展开为未来一段窗口内的单次通知。

## 9. 安全与隐私

- P2P 设备必须经过受信任关系验证；设备撤销要纳入设计。
- 不把学习数据写入日志或诊断上报。
- 评估 Ditto 本地存储加密能力、密钥管理方式和备份文件保护方式。
- 桌面端文件权限、移动端沙盒权限按平台默认最小权限。
- 备份导出可选密码加密作为 P1；MVP 至少明确备份是明文还是加密，不能含糊。
- 不承诺端到端加密，除非完成威胁建模与实测。

## 10. 外部服务与后端

MVP 不自建业务后端，不要求 Firebase、Supabase、云数据库或推送服务。若未来引入服务器，只用于用户明确启用的备份/中继能力，不改变本地优先原则。

## 11. 技术参考

- Ditto 4.13 Flutter Windows 支持公告：<https://www.ditto.com/blog/ditto-4-13-roundup-windows-support-optimized-queries-and-smarter-reconnection>
- Ditto 开发者资料：<https://resources.ditto.live/developers>
- Flutter 平台支持：<https://docs.flutter.dev/reference/supported-platforms>
- Flutter Local Notifications：<https://pub.dev/packages/flutter_local_notifications>
- Ditto License Terms：<https://www.ditto.com/legal/supplemental/license>
