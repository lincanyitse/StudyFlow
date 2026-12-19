import 'package:studyflow/domain/study_events/study_event.dart';

enum TaskProgress { open, completed }

final class TaskProgressView {
  const TaskProgressView({required this.progress, required this.minutes});

  final TaskProgress progress;
  final int minutes;
}

Set<String> correctedEventIds(Iterable<StudyEvent> events) {
  return {
    for (final event in events)
      if (event.type == StudyEventType.taskReopened &&
          event.correctsEventId != null)
        event.correctsEventId!,
  };
}

TaskProgressView projectTask(Iterable<StudyEvent> events) {
  final sorted = [...events]..sort(compareStudyEvents);
  final corrected = correctedEventIds(sorted);
  var completed = false;
  var minutes = 0;
  for (final event in sorted) {
    if (event.type.countsMinutes && !corrected.contains(event.id)) {
      minutes += event.durationMinutes ?? 0;
    }
    switch (event.type) {
      case StudyEventType.taskCompleted:
        completed = true;
      case StudyEventType.taskReopened:
        completed = false;
      case StudyEventType.studyStarted ||
          StudyEventType.studyCompleted ||
          StudyEventType.manualDurationRecorded:
        break;
    }
  }
  return TaskProgressView(
    progress: completed ? TaskProgress.completed : TaskProgress.open,
    minutes: minutes,
  );
}
