import 'dart:convert';
import 'dart:io';

import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/data/repositories/atomic_file.dart';
import 'package:studyflow/data/repositories/local_settings.dart';

final class LocalSettingsStore {
  LocalSettingsStore(this.file, {IdGenerator? ids})
    : _ids = ids ?? UuidV7Generator();

  final File file;
  final IdGenerator _ids;
  final SerialQueue _queue = SerialQueue();

  Future<LocalSettings> load() async {
    if (!file.existsSync()) {
      final created = LocalSettings(deviceId: _ids.next());
      await save(created);
      return created;
    }
    final decoded = _decode(await file.readAsString());
    if (decoded == null) {
      final created = LocalSettings(deviceId: _ids.next());
      await save(created);
      return created;
    }
    return decoded;
  }

  Future<void> save(LocalSettings settings) {
    return _queue.enqueue(
      () => writeTextAtomically(
        file,
        '${encodeCanonicalJson(settings.toJson())}\n',
      ),
    );
  }

  LocalSettings? _decode(String text) {
    try {
      final json = jsonDecode(text);
      final object = JsonObject.parse(json, {
        'deviceId',
        'theme',
        'remindersEnabled',
      });
      if (object case Success(:final value)) {
        final deviceId = value.string('deviceId');
        final theme = value.optionalString('theme');
        final reminders = value.optionalBoolean('remindersEnabled');
        if (deviceId case Success(:final value)) {
          if (value.trim().isEmpty) {
            return null;
          }
          return LocalSettings(
            deviceId: value,
            theme: ThemePreference.parse(
              theme is Success<String?, String> ? theme.value : null,
            ),
            remindersEnabled: reminders is Success<bool?, String>
                ? reminders.value ?? true
                : true,
          );
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
