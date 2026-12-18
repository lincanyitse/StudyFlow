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
