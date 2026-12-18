# 09 · 提醒策略

## 1. 基本原则

提醒由每台设备的操作系统本地调度，不依赖云端推送。提醒规则可以跨设备同步，但每台设备应独立注册、取消与管理本地通知。

## 2. 推荐实现

定义平台抽象：

```dart
abstract interface class ReminderScheduler {
  Future<ReminderCapabilities> getCapabilities();
  Future<PermissionState> requestPermission();
  Future<void> scheduleOneShot(ReminderOccurrence occurrence);
  Future<void> cancel(String localNotificationId);
  Future<void> rebuildSchedule(List<ReminderRule> rules);
}
```

`ReminderRule` 是业务数据；`ReminderOccurrence` 是当前设备未来某一时刻的单次通知实例。规则改变后重新生成未来窗口内的 occurrence。

## 3. 平台能力矩阵（基于所选插件当前公开限制）

| 平台 | 展示通知 | 插件提供系统定时队列 | 注意事项 |
|---|---|---|---|
| Android | 支持 | 支持 | Android 13+ 权限；精确闹钟权限/系统设置与 OEM 后台限制需测试 |
| iOS | 支持 | 支持 | 系统待处理通知数量上限为 64；按滚动窗口排程 |
| macOS | 支持 | 支持（现代 API） | 不使用旧版已弃用 schedule API；需要权限 |
| Windows | 支持 | 单次排程可用 | 插件不支持 repeating notification；重复规则由应用展开为多次单发 |
| Linux | 支持 | **不支持** | 插件文档说明因缺少 scheduler API，不支持 scheduled/pending notifications |

因此，Linux 首期只能承诺应用运行期间的提醒检查/展示，或在后续增加 systemd user timer 等平台原生调度集成；不能在 MVP 文案中宣称 Linux 关闭应用后也可靠定时提醒。

## 4. 滚动排程策略

- Android / iOS / Windows / macOS：应用启动、规则变更、时区变更后，重新计算未来 7–30 天的单次提醒。
- iOS：待处理通知数量控制在系统上限以内，预留其他通知空间，建议最多占用 40–50 条。
- Windows：不调用插件不支持的周期通知 API；使用单次通知请求。
- Linux：MVP 仅应用运行时检查到期提醒；P1 评估 systemd user timer / 桌面环境差异。

## 5. 时区与夏令时

- 保存 IANA 时区 ID，例如 `Asia/Singapore`。
- 每日 20:00 应解释为「用户当前配置时区的 20:00」，不固定为创建时的 UTC 偏移。
- 时区切换时重算未来提醒。
- 夏令时不存在/重复时间需要明确规则：不存在的本地时间顺延到下一个有效时刻；重复时间只触发一次，具体行为在测试中固定。

## 6. 权限体验

- 首次启动不立即强制申请；用户创建第一条提醒时解释用途并请求。
- 用户拒绝权限后仍可正常管理任务。
- 设置页提供权限状态和系统设置入口。
- 系统限制或平台缺口要显示清晰说明。

## 7. 提醒 ID 与幂等

Notification ID 由稳定规则 ID + occurrence 日期/时间生成，保证重排时可以更新或取消旧请求。设备本地保存排程版本，避免重复注册。通知 payload 至少包含 `taskId` 或 `goalId`。

## 8. 风险来源

`flutter_local_notifications` 官方包说明：Android 厂商定制系统可能限制后台运行；iOS 有最多 64 条 pending notifications 的限制；Linux 插件不支持 scheduled/pending notifications；Windows 不支持周期通知。详情见 <https://pub.dev/packages/flutter_local_notifications>。
