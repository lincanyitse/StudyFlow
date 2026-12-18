# StudyFlow 项目初始文档包

> 临时项目名：StudyFlow（待正式命名）  
> 文档版本：v0.1.0 · 初始讨论基线  
> 日期：2026-12-18  
> 产品定位：离线优先、跨设备的个人学习计划与知识复习工具

## 1. 这是什么

StudyFlow 希望把「学习计划、日常提醒、学习记录、知识卡片与间隔复习」放进一个本地优先的跨平台应用。用户在没有互联网时仍能查看、创建和修改自己的学习数据；多台设备在有可用的近距离网络或局域网连接时，通过 P2P 同步交换离线期间的变更。产品不要求用户购买云同步服务，也不把云端账号作为核心使用前提。

本包是项目启动阶段的产品与设计基线，不是已经完成技术验证的实施规格。所有标记为「待 PoC」的能力必须先验证，再冻结实现方案。

## 2. 当前关键决策

| 项目 | 初始决策 | 状态 |
|---|---|---|
| 产品范围 | Android、iOS、Windows、macOS、Linux | 目标范围；逐个平台验收 |
| UI 框架 | Flutter / Dart | 初步确定 |
| 离线数据与 P2P 同步 | Ditto Flutter SDK | 候选核心组件；需完成 SDK、授权、网络路径 PoC |
| 本地通知 | `flutter_local_notifications` + 必要时平台原生补充 | 初步选择；Linux 定时提醒有明确缺口 |
| Web | 不纳入首期 | 暂缓 |
| 账号与云端 | 首期不要求账号、不依赖云端服务 | 产品原则 |
| 项目名称 | StudyFlow | 临时名，不代表商标或域名可用 |

## 3. 阅读顺序

1. [项目企划书](docs/00-project-charter.md)
2. [产品需求文档（PRD）](docs/01-product-requirements.md)
3. [范围与路线图](docs/02-scope-roadmap.md)
4. [信息架构](docs/03-information-architecture.md)
5. [交互原型说明](docs/04-interaction-prototype.md)
6. [UI 设计规范](docs/05-ui-design-guidelines.md)
7. [技术架构](docs/06-technical-architecture.md)
8. [数据模型](docs/07-data-model.md)
9. [离线与同步策略](docs/08-offline-sync.md)
10. [提醒策略](docs/09-reminder-strategy.md)
11. [PoC 与验收计划](docs/10-poc-acceptance.md)
12. [风险与待决策事项](docs/11-risks-decisions.md)

可交互的静态 HTML 原型在 `prototype/index.html`，无需安装依赖，浏览器直接打开即可。

## 4. 当前明确不做

- 不做课程交易、直播课堂、社区、排行榜或社交关系。
- 不做多租户、团队协作、教师/学生角色体系。
- 不做 LLM 自动生成学习计划或 AI Agent 工作流。
- 不把云端账号、推送服务、远程 API 作为核心路径。
- 不在首期承诺 Web 与完整离线能力。
- 不把 Linux 桌面端「应用关闭后仍可靠定时提醒」列入 MVP 保证项；需单独评估 systemd user timer 等系统集成方案。

## 5. 版本与变更规则

- PRD 与架构版本：`0.x` 表示讨论和验证阶段；`1.0` 才作为实施冻结基线。
- 每次范围、技术决策或数据模型改变，都在 `11-risks-decisions.md` 追加决策记录。
- 不因「未来可能需要」提前加入账号、多用户、服务器、插件系统或复杂同步编排。

## 6. 外部资料（核对日期：2026-12-18）

- Ditto 4.13 官方发布说明（2025-11-25）：Flutter 增加 Windows 支持，官方说明现有 Flutter 集成无需改代码即可将 Windows 作为目标平台。<https://www.ditto.com/blog/ditto-4-13-roundup-windows-support-optimized-queries-and-smarter-reconnection>
- Ditto 开发者资料：离线本地数据可读写，设备重新建立连接后同步；介绍 BLE、P2P Wi-Fi、LAN 等传输。<https://resources.ditto.live/developers>
- Ditto SDK License Terms：P2P Sync 的授权范围与 Cloud Sync-Only 区分，正式发布前须确认具体 Order Form / 授权。<https://www.ditto.com/legal/supplemental/license>
- Flutter 官方平台矩阵：<https://docs.flutter.dev/reference/supported-platforms>
- `flutter_local_notifications` 平台说明与限制：<https://pub.dev/packages/flutter_local_notifications>

> 特别说明：Ditto 的 Flutter Windows 支持以官方 4.13 公告为基准；pub.dev 的平台元数据可能滞后。项目实施时仍须验证选定 SDK 版本、五个平台构建产物及实际同步路径。
