import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/data/backup/backup_archive.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

void main() {
  const backups = BackupArchive();

  test(
    'rejects a missing file, a bad checksum, a duplicate id, and a new version',
    () {
      final bytes = backups.export(
        snapshot: _snapshot(),
        createdAt: DateTime.utc(2026, 12, 18),
        deviceId: 'device',
      );
      expect(
        backups.decodeSnapshot(_without(bytes, 'goals.json')),
        isA<Failure<StudySnapshot, String>>(),
      );
      expect(
        backups.decodeSnapshot(
          _replace(
            bytes,
            'goals.json',
            utf8.encode('[]\n'),
            updateChecksum: false,
          ),
        ),
        isA<Failure<StudySnapshot, String>>(),
      );
      final goals =
          jsonDecode(utf8.decode(_file(bytes, 'goals.json'))) as List<Object?>;
      goals.add(goals.first);
      expect(
        backups.decodeSnapshot(
          _replace(bytes, 'goals.json', utf8.encode('${jsonEncode(goals)}\n')),
        ),
        isA<Failure<StudySnapshot, String>>(),
      );
      final manifest = jsonDecode(
        utf8.decode(_file(bytes, 'manifest.json')),
      ) as Map<String, Object?>;
      manifest['formatVersion'] = 2;
      expect(
        backups.decodeSnapshot(
          _replace(
            bytes,
            'manifest.json',
            utf8.encode('${jsonEncode(manifest)}\n'),
          ),
        ),
        isA<Failure<StudySnapshot, String>>(),
      );
    },
  );
}

StudySnapshot _snapshot() {
  final audit = Audit(
    createdAt: DateTime.utc(2026, 12, 18),
    updatedAt: DateTime.utc(2026, 12, 18),
    createdByDeviceId: 'device',
    updatedByDeviceId: 'device',
    deletedAt: null,
  );
  return StudySnapshot(
    goals: [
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
        audit: audit,
      ),
    ],
    tasks: [
      StudyTask(
        id: 'task-1',
        schemaVersion: 1,
        goalId: 'goal-1',
        title: '精听',
        plannedDate: const LocalDate(2026, 12, 18),
        estimatedMinutes: 25,
        priority: TaskPriority.normal,
        reminderRuleId: null,
        audit: audit,
      ),
    ],
  );
}

Map<String, List<int>> _unzip(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  return {
    for (final file in archive.files) file.name: file.readBytes() ?? const [],
  };
}

Uint8List _without(Uint8List bytes, String name) {
  return encodeBackupZip(_unzip(bytes)..remove(name));
}

Uint8List _replace(
  Uint8List bytes,
  String name,
  List<int> content, {
  bool updateChecksum = true,
}) {
  final files = _unzip(bytes);
  files[name] = content;
  if (updateChecksum) {
    final lines = <String>[];
    final names =
        files.keys.where((item) => item != 'checksums.sha256').toList()..sort();
    for (final item in names) {
      lines.add('${sha256.convert(files[item]!).toString()}  $item');
    }
    files['checksums.sha256'] = utf8.encode('${lines.join('\n')}\n');
  }
  return encodeBackupZip(files);
}

List<int> _file(Uint8List bytes, String name) => _unzip(bytes)[name]!;
