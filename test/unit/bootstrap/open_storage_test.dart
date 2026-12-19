import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/bootstrap.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';

void main() {
  test('opening a directory keeps the snapshot and device id', () async {
    final directory = await Directory.systemTemp.createTemp('studyflow-open');
    addTearDown(() => directory.delete(recursive: true));
    final first = await openStudyStorage(directory);
    expect(first, isA<BootstrapReady>());
    final ready = first as BootstrapReady;
    expect(ready.report.steps[0].state, BootstrapStepState.ready);
    expect(ready.report.steps[1].state, BootstrapStepState.ready);
    expect(ready.report.steps[3].state, BootstrapStepState.ready);
    await ready.repository.saveGoal(
      LearningGoal(
        id: 'goal-1',
        schemaVersion: 1,
        title: '英语',
        description: '',
        status: GoalStatus.active,
        startDate: null,
        targetDate: null,
        weeklyTargetMinutes: null,
        colorKey: null,
        audit: Audit(
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          createdByDeviceId: ready.settings.deviceId,
          updatedByDeviceId: ready.settings.deviceId,
          deletedAt: null,
        ),
      ),
    );
    await ready.repository.dispose();

    final second = await openStudyStorage(directory);
    final reopened = second as BootstrapReady;
    expect(reopened.repository.read().goals.single.title, '英语');
    expect(reopened.settings.deviceId, ready.settings.deviceId);
    await reopened.repository.dispose();
  });

  test('a newer snapshot is reported without rewriting files', () async {
    final directory = await Directory.systemTemp.createTemp('studyflow-newer');
    addTearDown(() => directory.delete(recursive: true));
    await File('${directory.path}/snapshot.json').writeAsString(
      '{"goals":[{"id":"g","schemaVersion":2,"title":"英语"}],"tasks":[],"studyEvents":[],"cards":[],"reviewEvents":[],"reminderRules":[]}',
    );
    final opened = await openStudyStorage(directory);
    expect(opened, isA<BootstrapStorageFailure>());
    expect(
      (opened as BootstrapStorageFailure).failure,
      SnapshotDecodeFailure.newerVersion,
    );
    expect(
      File('${directory.path}/snapshot.json').readAsStringSync(),
      contains('"schemaVersion":2'),
    );
  });
}
