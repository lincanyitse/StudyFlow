import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/repositories/file_study_repository.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/local_settings_store.dart';
import 'package:studyflow/data/repositories/snapshot_store.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

import '../../contract/study_repository_contract.dart';

void main() {
  runStudyRepositoryContract('file', () async {
    final directory = await _tempDir('studyflow-contract');
    return FileStudyRepository.open(FileSnapshotStore(directory));
  });

  test(
    'reopening the directory restores goals, tombstones, and events',
    () async {
      final directory = await _tempDir('studyflow-reopen');
      final store = FileSnapshotStore(directory);
      final repository = await FileStudyRepository.open(store);
      await repository.saveGoal(
        _goal(DateTime.utc(2026, 12, 19), deleted: true),
      );
      await repository.saveTask(_task());
      await repository.appendStudyEvent(_event('event-1'));
      await repository.appendStudyEvent(_event('event-1'));
      await repository.dispose();

      final reopened = await FileStudyRepository.open(
        FileSnapshotStore(directory),
      );
      expect(reopened.read().goals.single.isDeleted, isTrue);
      expect(reopened.read().studyEvents, hasLength(1));
      await reopened.dispose();
    },
  );

  test(
    'a missing primary file falls back to a complete temporary file',
    () async {
      final directory = await _tempDir('studyflow-tmp');
      final store = FileSnapshotStore(directory);
      final repository = await FileStudyRepository.open(store);
      await repository.saveGoal(_goal(DateTime.utc(2026, 12, 18)));
      await repository.dispose();
      final primary = File('${directory.path}/snapshot.json');
      await primary.rename('${directory.path}/snapshot.json.tmp');

      final reopened = await FileStudyRepository.open(
        FileSnapshotStore(directory),
      );
      expect(reopened.read().goals, hasLength(1));
      await reopened.dispose();
    },
  );

  test('a corrupt primary file falls back to the backup', () async {
    final directory = await _tempDir('studyflow-bak');
    final store = FileSnapshotStore(directory);
    final repository = await FileStudyRepository.open(store);
    await repository.saveGoal(_goal(DateTime.utc(2026, 12, 18)));
    await repository.saveGoal(_goal(DateTime.utc(2026, 12, 19)));
    await repository.dispose();
    final primary = File('${directory.path}/snapshot.json');
    await primary.writeAsString('{');

    final reopened = await FileStudyRepository.open(
      FileSnapshotStore(directory),
    );
    expect(reopened.read().goals.single.updatedAt, DateTime.utc(2026, 12, 18));
    await reopened.dispose();
  });

  test('corrupt primary and backup files are left untouched', () async {
    final directory = await _tempDir('studyflow-bad');
    await File('${directory.path}/snapshot.json').writeAsString('{');
    await File('${directory.path}/snapshot.json.bak').writeAsString('{');

    expect(
      () => FileStudyRepository.open(FileSnapshotStore(directory)),
      throwsA(
        isA<SnapshotStoreException>().having(
          (error) => error.failure,
          'failure',
          SnapshotDecodeFailure.corrupt,
        ),
      ),
    );
    expect(await File('${directory.path}/snapshot.json').readAsString(), '{');
    expect(
      await File('${directory.path}/snapshot.json.bak').readAsString(),
      '{',
    );
  });

  test('a newer schema is distinct from a corrupt file', () async {
    final directory = await _tempDir('studyflow-new');
    await File('${directory.path}/snapshot.json').writeAsString('''
{"goals":[{"id":"g","schemaVersion":2,"title":"英语"}],"tasks":[],"studyEvents":[],"cards":[],"reviewEvents":[],"reminderRules":[]}
''');
    expect(
      () => FileStudyRepository.open(FileSnapshotStore(directory)),
      throwsA(
        isA<SnapshotStoreException>().having(
          (error) => error.failure,
          'failure',
          SnapshotDecodeFailure.newerVersion,
        ),
      ),
    );
  });

  test('concurrent writes finish in call order', () async {
    final directory = await _tempDir('studyflow-order');
    final repository = await FileStudyRepository.open(
      FileSnapshotStore(directory),
    );
    final first = repository.saveGoal(_goal(DateTime.utc(2026, 12, 18)));
    final second = repository.saveGoal(_goal(DateTime.utc(2026, 12, 19)));
    await Future.wait([first, second]);
    await repository.dispose();
    final reopened = await FileStudyRepository.open(
      FileSnapshotStore(directory),
    );
    expect(reopened.read().goals.single.description, contains('2026-12-19'));
    await reopened.dispose();
  });

  test('local settings keep the device id across loads', () async {
    final directory = await _tempDir('studyflow-settings');
    final store = LocalSettingsStore(File('${directory.path}/settings.json'));
    final created = await store.load();
    await store.save(created.copyWith(theme: ThemePreference.dark));
    final loaded = await store.load();
    expect(loaded.deviceId, created.deviceId);
    expect(loaded.theme, ThemePreference.dark);
    expect(loaded.remindersEnabled, isTrue);
  });

  test(
    'corrupt files can be copied and quarantined without deletion',
    () async {
      final directory = await _tempDir('studyflow-keep');
      final store = FileSnapshotStore(directory);
      await File('${directory.path}/snapshot.json').writeAsString('{');
      await File('${directory.path}/snapshot.json.bak').writeAsString('{');
      final exports = Directory('${directory.path}/exports');
      expect(await store.copySnapshotFiles(exports), 2);
      expect(File('${directory.path}/snapshot.json').existsSync(), isTrue);
      expect(await store.promoteBackup(), SnapshotDecodeFailure.corrupt);
      expect(File('${directory.path}/snapshot.json').readAsStringSync(), '{');
      await store.quarantine();
      expect(File('${directory.path}/snapshot.json').existsSync(), isFalse);
      expect(
        directory.listSync().whereType<File>().any(
          (file) => file.path.contains('.kept-'),
        ),
        isTrue,
      );
      final reopened = await FileStudyRepository.open(store);
      expect(reopened.read().goals, isEmpty);
    },
  );
}

Future<Directory> _tempDir(String name) async {
  final directory = await Directory.systemTemp.createTemp(name);
  addTearDown(() => directory.delete(recursive: true));
  return directory;
}

LearningGoal _goal(DateTime updatedAt, {bool deleted = false}) {
  return LearningGoal(
    id: 'goal-1',
    schemaVersion: 1,
    title: '英语',
    description: updatedAt.toIso8601String(),
    status: GoalStatus.active,
    startDate: null,
    targetDate: null,
    weeklyTargetMinutes: null,
    colorKey: null,
    audit: Audit(
      createdAt: DateTime.utc(2026),
      updatedAt: updatedAt,
      createdByDeviceId: 'device',
      updatedByDeviceId: 'device',
      deletedAt: deleted ? updatedAt : null,
    ),
  );
}

StudyTask _task() {
  return StudyTask(
    id: 'task-1',
    schemaVersion: 1,
    goalId: null,
    title: '精听',
    plannedDate: const LocalDate(2026, 12, 18),
    estimatedMinutes: 25,
    priority: TaskPriority.normal,
    reminderRuleId: null,
    audit: Audit(
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      createdByDeviceId: 'device',
      updatedByDeviceId: 'device',
      deletedAt: null,
    ),
  );
}

StudyEvent _event(String id) {
  return StudyEvent(
    id: id,
    schemaVersion: 1,
    taskId: 'task-1',
    type: StudyEventType.manualDurationRecorded,
    occurredAt: DateTime.utc(2026, 12, 18),
    durationMinutes: 5,
    note: null,
    deviceId: 'device',
    correctsEventId: null,
  );
}
