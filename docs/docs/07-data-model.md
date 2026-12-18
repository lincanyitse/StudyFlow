# 07 · 数据模型（初稿）

**原则**：稳定 ID、显式 schemaVersion、事件优先、设备本地副作用隔离、可导出。

## 1. 对象分类

| 类别 | 实体 | 是否跨设备同步 | 说明 |
|---|---|---|---|
| 主数据 | LearningGoal | 是 | 学习目标 |
| 主数据 | StudyTask | 是 | 计划任务 |
| 事件 | StudyEvent | 是 | 学习发生、完成/撤销等事实 |
| 知识 | Flashcard | 是 | 纯文本卡片 |
| 事件 | ReviewEvent | 是 | 每次复习的结果 |
| 规则 | ReminderRule | 是（逻辑规则） | 用户希望何时提醒 |
| 设备配置 | DeviceReminderState | 否 | 当前设备通知权限、排程版本 |
| 设备信息 | DeviceProfile | 视 Ditto 身份方案决定 | 设备名称、最后出现时间等 |
| 投影 | ReviewState / GoalProgress | 可重建 | 从事件推导的查询视图 |

## 2. 通用字段

```json
{
  "id": "uuid-or-ulid",
  "schemaVersion": 1,
  "createdAt": "2026-12-18T10:00:00Z",
  "updatedAt": "2026-12-18T10:00:00Z",
  "createdByDeviceId": "device-id",
  "deletedAt": null
}
```

时间以 UTC ISO-8601 或 epoch millis 存储，同时在带日历语义的规则上保存 IANA 时区 ID。禁止只存 `2026-12-18 20:00` 这类不含时区的字符串。

## 3. LearningGoal

```json
{
  "id": "goal-uuid",
  "schemaVersion": 1,
  "title": "英语听力",
  "description": "每周进行听力训练",
  "status": "active",
  "startDate": "2026-12-18",
  "targetDate": null,
  "weeklyTargetMinutes": 150,
  "colorKey": "green",
  "createdAt": "2026-12-18T10:00:00Z",
  "updatedAt": "2026-12-18T10:00:00Z"
}
```

## 4. StudyTask

```json
{
  "id": "task-uuid",
  "schemaVersion": 1,
  "goalId": "goal-uuid",
  "title": "精听一段 5 分钟材料",
  "plannedDate": "2026-12-19",
  "estimatedMinutes": 25,
  "priority": "normal",
  "status": "open",
  "reminderRuleId": "reminder-uuid",
  "createdAt": "2026-12-18T10:00:00Z",
  "updatedAt": "2026-12-18T10:00:00Z"
}
```

`status` 可作为便捷投影，但完成历史必须由 StudyEvent 记录支持，避免直接覆盖造成历史丢失。

## 5. StudyEvent（追加式）

```json
{
  "id": "event-uuid",
  "schemaVersion": 1,
  "taskId": "task-uuid",
  "type": "task_completed",
  "occurredAt": "2026-12-19T12:15:00Z",
  "durationMinutes": 28,
  "note": "完成第一轮精听",
  "deviceId": "device-id"
}
```

事件类型初始值：`study_started`、`study_completed`、`task_completed`、`task_reopened`、`manual_duration_recorded`。事件 ID 必须全局唯一；同一用户重复点击不得生成重复完成记录。

## 6. Flashcard 与 ReviewEvent

```json
{
  "id": "card-uuid",
  "schemaVersion": 1,
  "goalId": "goal-uuid",
  "front": "Java volatile 解决什么问题？",
  "back": "可见性与一定的有序性保证，不保证复合操作原子性。",
  "tags": ["java", "concurrency"],
  "archived": false
}
```

```json
{
  "id": "review-event-uuid",
  "schemaVersion": 1,
  "cardId": "card-uuid",
  "rating": "good",
  "reviewedAt": "2026-12-19T12:30:00Z",
  "algorithmVersion": "sm2-inspired-v1",
  "deviceId": "device-id"
}
```

首期复习算法建议采用可解释的 SM-2-inspired 简化版本。算法参数必须版本化；ReviewEvent 是事实来源，下一次 dueAt 由事件历史与算法版本计算生成。

## 7. ReminderRule 与 DeviceReminderState

逻辑提醒规则可以同步，例如 `timeOfDay=20:00`、`daysOfWeek=[1,2,3,4,5]`、`timezone=Asia/Singapore`。实际已注册的系统通知 ID、权限状态、最近排程时间、平台能力只能保存在本设备，不应同步到其他设备。

## 8. 冲突处理初步策略

- 事件型数据：追加写入，按唯一 ID 去重；不以最后写入覆盖事件历史。
- 普通主数据：字段级/文档级策略待 Ditto 实测；冲突 UI 只针对重要用户编辑字段。
- 删除：使用 tombstone，保留足够时间供离线设备收到删除信息。
- 派生数据：可从主数据和事件重建，不作为权威数据。
- 用户同时在两台设备修改同一张卡片答案：PoC 验证 Ditto 冲突行为，产品层考虑保留冲突副本，而不是静默丢弃一方。

## 9. 数据导出格式

```text
studyflow-backup-YYYYMMDD.zip
├── manifest.json
├── goals.json
├── tasks.json
├── study-events.json
├── flashcards.json
├── review-events.json
├── reminder-rules.json
└── checksums.sha256
```

恢复前检查版本、校验和、必需文件与 ID 唯一性。导入策略支持「覆盖当前空间」或「合并导入」；MVP 可先提供覆盖恢复，但必须二次确认并先创建当前数据备份。
