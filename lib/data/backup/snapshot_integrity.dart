import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';

Result<StudySnapshot, String> validateSnapshot(StudySnapshot snapshot) {
  final duplicate = _duplicate(snapshot);
  if (duplicate != null) {
    return Failure(duplicate);
  }
  final goalIds = snapshot.goals.map((goal) => goal.id).toSet();
  final taskIds = snapshot.tasks.map((task) => task.id).toSet();
  final cardIds = snapshot.cards.map((card) => card.id).toSet();
  final ruleIds = snapshot.reminderRules.map((rule) => rule.id).toSet();
  final eventIds = snapshot.studyEvents.map((event) => event.id).toSet();
  for (final task in snapshot.tasks) {
    if (task.goalId != null && !goalIds.contains(task.goalId)) {
      return Failure('任务 ${task.id} 引用了不存在的目标');
    }
    if (task.reminderRuleId != null && !ruleIds.contains(task.reminderRuleId)) {
      return Failure('任务 ${task.id} 引用了不存在的提醒');
    }
  }
  for (final event in snapshot.studyEvents) {
    if (!taskIds.contains(event.taskId)) {
      return Failure('学习事件 ${event.id} 引用了不存在的任务');
    }
    if (event.correctsEventId != null &&
        !eventIds.contains(event.correctsEventId)) {
      return Failure('学习事件 ${event.id} 更正了不存在的事件');
    }
  }
  for (final card in snapshot.cards) {
    if (card.goalId != null && !goalIds.contains(card.goalId)) {
      return Failure('卡片 ${card.id} 引用了不存在的目标');
    }
  }
  for (final event in snapshot.reviewEvents) {
    if (!cardIds.contains(event.cardId)) {
      return Failure('复习事件 ${event.id} 引用了不存在的卡片');
    }
  }
  for (final rule in snapshot.reminderRules) {
    if (rule.taskId != null && !taskIds.contains(rule.taskId)) {
      return Failure('提醒 ${rule.id} 引用了不存在的任务');
    }
    if (rule.goalId != null && !goalIds.contains(rule.goalId)) {
      return Failure('提醒 ${rule.id} 引用了不存在的目标');
    }
  }
  return Success(snapshot);
}

String? _duplicate(StudySnapshot snapshot) {
  String? repeated<T>(List<T> items, String Function(T item) id, String label) {
    final seen = <String>{};
    for (final item in items) {
      if (!seen.add(id(item))) {
        return '$label id 重复：${id(item)}';
      }
    }
    return null;
  }

  return repeated(snapshot.goals, (goal) => goal.id, '目标') ??
      repeated(snapshot.tasks, (task) => task.id, '任务') ??
      repeated(snapshot.studyEvents, (event) => event.id, '学习事件') ??
      repeated(snapshot.cards, (card) => card.id, '卡片') ??
      repeated(snapshot.reviewEvents, (event) => event.id, '复习事件') ??
      repeated(snapshot.reminderRules, (rule) => rule.id, '提醒');
}
