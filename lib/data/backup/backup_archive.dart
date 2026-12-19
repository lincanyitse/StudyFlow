import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/utc_instant.dart';
import 'package:studyflow/data/backup/snapshot_integrity.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

const backupFormatVersion = 1;

const backupFileNames = [
  'manifest.json',
  'goals.json',
  'tasks.json',
  'study-events.json',
  'flashcards.json',
  'review-events.json',
  'reminder-rules.json',
];

const _countKeys = [
  'goals',
  'tasks',
  'studyEvents',
  'flashcards',
  'reviewEvents',
  'reminderRules',
];

final class RestorePreview {
  const RestorePreview({
    required this.formatVersion,
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.createdByDeviceId,
    required this.counts,
    required this.encrypted,
  });

  final int formatVersion;
  final int schemaVersion;
  final String appVersion;
  final DateTime createdAt;
  final String createdByDeviceId;
  final Map<String, int> counts;
  final bool encrypted;
}

final class BackupArchive {
  const BackupArchive({this.appVersion = '0.1.0'});

  final String appVersion;

  Uint8List export({
    required StudySnapshot snapshot,
    required DateTime createdAt,
    required String deviceId,
  }) {
    final files = <String, List<int>>{
      'goals.json': _bytes([
        for (final goal in _byId(snapshot.goals, (goal) => goal.id))
          goal.toJson(),
      ]),
      'tasks.json': _bytes([
        for (final task in _byId(snapshot.tasks, (task) => task.id))
          task.toJson(),
      ]),
      'study-events.json': _bytes([
        for (final event in [...snapshot.studyEvents]..sort(compareStudyEvents))
          event.toJson(),
      ]),
      'flashcards.json': _bytes([
        for (final card in _byId(snapshot.cards, (card) => card.id))
          card.toJson(),
      ]),
      'review-events.json': _bytes([
        for (final event in [
          ...snapshot.reviewEvents,
        ]..sort(compareReviewEvents))
          event.toJson(),
      ]),
      'reminder-rules.json': _bytes([
        for (final rule in _byId(snapshot.reminderRules, (rule) => rule.id))
          rule.toJson(),
      ]),
    };
    files['manifest.json'] = _bytes({
      'formatVersion': backupFormatVersion,
      'schemaVersion': supportedSchemaVersion,
      'appVersion': appVersion,
      'createdAt': UtcInstant.format(createdAt),
      'createdByDeviceId': deviceId,
      'counts': {
        'goals': snapshot.goals.length,
        'tasks': snapshot.tasks.length,
        'studyEvents': snapshot.studyEvents.length,
        'flashcards': snapshot.cards.length,
        'reviewEvents': snapshot.reviewEvents.length,
        'reminderRules': snapshot.reminderRules.length,
      },
      'encrypted': false,
    });
    final checksumLines = <String>[];
    final names = files.keys.toList()..sort();
    for (final name in names) {
      checksumLines.add('${sha256.convert(files[name]!).toString()}  $name');
    }
    files['checksums.sha256'] = utf8.encode('${checksumLines.join('\n')}\n');
    return encodeBackupZip(files);
  }

  Result<RestorePreview, String> inspect(Uint8List bytes) {
    return _read(bytes).map((result) => result.$2);
  }

  Result<StudySnapshot, String> decodeSnapshot(Uint8List bytes) {
    return _read(bytes).map((result) => result.$1);
  }

  Result<(StudySnapshot, RestorePreview), String> _read(Uint8List bytes) {
    return _readFiles(bytes).flatMap((parsed) {
      final (stored, preview) = parsed;
      return _decodeSnapshot(stored).flatMap((snapshot) {
        final actualCounts = [
          snapshot.goals.length,
          snapshot.tasks.length,
          snapshot.studyEvents.length,
          snapshot.cards.length,
          snapshot.reviewEvents.length,
          snapshot.reminderRules.length,
        ];
        for (var index = 0; index < _countKeys.length; index++) {
          if (preview.counts[_countKeys[index]] != actualCounts[index]) {
            return const Failure('清单中的数量和文件内容不一致');
          }
        }
        return validateSnapshot(snapshot).map((valid) => (valid, preview));
      });
    });
  }
}

Result<(Map<String, List<int>>, RestorePreview), String> _readFiles(
  Uint8List bytes,
) {
  final files = _unzip(bytes);
  if (files case Failure(:final error)) {
    return Failure(error);
  }
  final stored = (files as Success<Map<String, List<int>>, String>).value;
  final checksumError = _verifyChecksums(stored);
  if (checksumError != null) {
    return Failure(checksumError);
  }
  return _manifest(stored).map((preview) => (stored, preview));
}

Result<StudySnapshot, String> _decodeSnapshot(Map<String, List<int>> stored) {
  final goals = _decodeList(
    stored['goals.json']!,
    LearningGoal.decode,
    (goal) => goal.id,
  );
  if (goals case Failure(:final error)) {
    return Failure(error);
  }
  final tasks = _decodeList(
    stored['tasks.json']!,
    StudyTask.decode,
    (task) => task.id,
  );
  if (tasks case Failure(:final error)) {
    return Failure(error);
  }
  final events = _decodeList(
    stored['study-events.json']!,
    StudyEvent.decode,
    (event) => event.id,
  );
  if (events case Failure(:final error)) {
    return Failure(error);
  }
  final cards = _decodeList(
    stored['flashcards.json']!,
    Flashcard.decode,
    (card) => card.id,
  );
  if (cards case Failure(:final error)) {
    return Failure(error);
  }
  final reviews = _decodeList(
    stored['review-events.json']!,
    ReviewEvent.decode,
    (event) => event.id,
  );
  if (reviews case Failure(:final error)) {
    return Failure(error);
  }
  final rules = _decodeList(
    stored['reminder-rules.json']!,
    ReminderRule.decode,
    (rule) => rule.id,
  );
  if (rules case Failure(:final error)) {
    return Failure(error);
  }
  return Success(
    StudySnapshot(
      goals: (goals as Success<List<LearningGoal>, String>).value,
      tasks: (tasks as Success<List<StudyTask>, String>).value,
      studyEvents: (events as Success<List<StudyEvent>, String>).value,
      cards: (cards as Success<List<Flashcard>, String>).value,
      reviewEvents: (reviews as Success<List<ReviewEvent>, String>).value,
      reminderRules: (rules as Success<List<ReminderRule>, String>).value,
    ),
  );
}

List<int> _bytes(Object? value) {
  return utf8.encode('${encodeCanonicalJson(value)}\n');
}

List<T> _byId<T>(List<T> items, String Function(T item) id) {
  return [...items]..sort((left, right) => id(left).compareTo(id(right)));
}

/// Encodes files as a deterministic uncompressed zip (fixed timestamp, sorted
/// names) so identical backups produce identical bytes.
Uint8List encodeBackupZip(Map<String, List<int>> files) {
  final stamp = DateTime.utc(2026);
  final archive = Archive();
  final names = files.keys.toList()..sort();
  for (final name in names) {
    final content = files[name]!;
    archive.addFile(
      ArchiveFile(name, content.length, content)
        ..compression = CompressionType.none
        ..lastModTime = stamp.millisecondsSinceEpoch ~/ 1000,
    );
  }
  return Uint8List.fromList(ZipEncoder().encode(archive, modified: stamp));
}

Result<Map<String, List<int>>, String> _unzip(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } on Object {
    return const Failure('备份不是有效的 zip');
  }
  final files = <String, List<int>>{};
  for (final file in archive.files) {
    if (!file.isFile) {
      continue;
    }
    files[file.name] = file.readBytes() ?? const [];
  }
  for (final name in backupFileNames) {
    if (!files.containsKey(name)) {
      return Failure('备份缺少 $name');
    }
  }
  if (!files.containsKey('checksums.sha256')) {
    return const Failure('备份缺少 checksums.sha256');
  }
  return Success(files);
}

String? _verifyChecksums(Map<String, List<int>> files) {
  final lines = utf8.decode(files['checksums.sha256']!).trim().split('\n');
  final declared = <String, String>{};
  for (final line in lines.where((line) => line.isNotEmpty)) {
    final split = line.split('  ');
    if (split.length != 2) {
      return '校验和格式不正确';
    }
    declared[split[1]] = split[0];
  }
  for (final name in backupFileNames) {
    final actual = sha256.convert(files[name]!).toString();
    if (declared[name] != actual) {
      return '$name 的校验和不匹配';
    }
  }
  return null;
}

Result<RestorePreview, String> _manifest(Map<String, List<int>> files) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(files['manifest.json']!));
  } on Object {
    return const Failure('清单不是有效的 JSON');
  }
  final object = JsonObject.parse(decoded, {
    'formatVersion',
    'schemaVersion',
    'appVersion',
    'createdAt',
    'createdByDeviceId',
    'counts',
    'encrypted',
  });
  if (object case Failure(:final error)) {
    return Failure(error);
  }
  final json = (object as Success<JsonObject, String>).value;
  final format = json.integer('formatVersion');
  if (format case Failure(:final error)) {
    return Failure(error);
  }
  final formatVersion = (format as Success<int, String>).value;
  if (formatVersion != backupFormatVersion) {
    return Failure('不支持的备份版本：$formatVersion');
  }
  final schema = json.integer('schemaVersion');
  if (schema case Failure(:final error)) {
    return Failure(error);
  }
  final schemaVersion = (schema as Success<int, String>).value;
  if (schemaVersion != supportedSchemaVersion) {
    return Failure('不支持的 schemaVersion：$schemaVersion');
  }
  final version = json.string('appVersion');
  if (version case Failure(:final error)) {
    return Failure(error);
  }
  final createdText = json.string('createdAt');
  if (createdText case Failure(:final error)) {
    return Failure(error);
  }
  final created = UtcInstant.parse(
    (createdText as Success<String, String>).value,
  );
  if (created case Failure(:final error)) {
    return Failure(error);
  }
  final device = json.string('createdByDeviceId');
  if (device case Failure(:final error)) {
    return Failure(error);
  }
  final encrypted = json.boolean('encrypted');
  if (encrypted case Failure(:final error)) {
    return Failure(error);
  }
  final countsValue = decoded is Map ? decoded['counts'] : null;
  if (countsValue is! Map) {
    return const Failure('清单缺少数量');
  }
  final counts = <String, int>{};
  for (final key in _countKeys) {
    final value = countsValue[key];
    if (value is! int) {
      return Failure('清单数量 $key 不正确');
    }
    counts[key] = value;
  }
  return Success(
    RestorePreview(
      formatVersion: formatVersion,
      schemaVersion: schemaVersion,
      appVersion: (version as Success<String, String>).value,
      createdAt: (created as Success<DateTime, String>).value,
      createdByDeviceId: (device as Success<String, String>).value,
      counts: counts,
      encrypted: (encrypted as Success<bool, String>).value,
    ),
  );
}

Result<List<T>, String> _decodeList<T>(
  List<int> bytes,
  Result<T, String> Function(Object? json) decode,
  String Function(T item) id,
) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on Object {
    return const Failure('备份文件不是有效的 JSON');
  }
  if (decoded is! List) {
    return const Failure('备份文件必须是数组');
  }
  final items = <T>[];
  final seen = <String>{};
  for (final item in decoded) {
    final result = decode(item);
    if (result case Failure(:final error)) {
      return Failure(error);
    }
    final value = (result as Success<T, String>).value;
    if (!seen.add(id(value))) {
      return Failure('id 重复：${id(value)}');
    }
    items.add(value);
  }
  return Success(items);
}
