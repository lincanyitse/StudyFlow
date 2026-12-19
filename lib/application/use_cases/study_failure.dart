enum StudyFailure {
  emptyTitle('名称不能为空'),
  emptyCard('卡片的问题和答案都不能为空'),
  negativeNumber('数值不能为负'),
  notFound('记录不存在'),
  deleted('记录已删除'),
  notCompleted('任务还没有完成'),
  invalidSchedule('提醒规则不完整'),
  invalidTimezone('时区无法识别'),
  confirmationRequired('需要确认后才能继续'),
  invalidBackup('备份无法恢复');

  const StudyFailure(this.message);

  final String message;
}
