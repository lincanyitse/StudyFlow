import 'package:studyflow/data/repositories/atomic_file.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';
import 'package:studyflow/data/repositories/snapshot_store.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

final class SnapshotStoreException implements Exception {
  const SnapshotStoreException(this.failure);

  final SnapshotDecodeFailure failure;

  @override
  String toString() => switch (failure) {
    SnapshotDecodeFailure.corrupt => '本地学习数据已损坏',
    SnapshotDecodeFailure.newerVersion => '本地学习数据来自更新版本的应用',
  };
}

/// Memory repository plus a durable snapshot. The future of each write
/// completes only after the snapshot is on disk.
final class FileStudyRepository implements StudyRepository {
  FileStudyRepository._(this._memory, this._store);

  final MemoryStudyRepository _memory;
  final SnapshotStore _store;
  final SerialQueue _queue = SerialQueue();

  static Future<FileStudyRepository> open(SnapshotStore store) async {
    final loaded = await store.read();
    if (loaded.failure != null) {
      throw SnapshotStoreException(loaded.failure!);
    }
    final memory = MemoryStudyRepository();
    final snapshot = loaded.snapshot;
    if (snapshot != null) {
      await memory.replaceAll(snapshot);
    }
    return FileStudyRepository._(memory, store);
  }

  @override
  StudySnapshot read() => _memory.read();

  @override
  Stream<StudySnapshot> watch() => _memory.watch();

  @override
  Future<void> saveGoal(LearningGoal goal) {
    return _persist(() => _memory.saveGoal(goal));
  }

  @override
  Future<void> saveTask(StudyTask task) {
    return _persist(() => _memory.saveTask(task));
  }

  @override
  Future<void> saveCard(Flashcard card) {
    return _persist(() => _memory.saveCard(card));
  }

  @override
  Future<void> saveRule(ReminderRule rule) {
    return _persist(() => _memory.saveRule(rule));
  }

  @override
  Future<void> appendStudyEvent(StudyEvent event) {
    return _persist(() => _memory.appendStudyEvent(event));
  }

  @override
  Future<void> appendReviewEvent(ReviewEvent event) {
    return _persist(() => _memory.appendReviewEvent(event));
  }

  @override
  Future<void> replaceAll(StudySnapshot snapshot) {
    return _persist(() => _memory.replaceAll(snapshot));
  }

  @override
  Future<void> clear() {
    return _persist(_memory.clear);
  }

  @override
  Future<void> dispose() => _memory.dispose();

  Future<void> _persist(Future<void> Function() change) {
    return _queue.enqueue(() async {
      await change();
      await _store.write(read().canonical);
    });
  }
}
