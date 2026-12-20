import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .map((file) {
        return (
          path: file.path.replaceAll('\\', '/'),
          imports: _importPattern
              .allMatches(file.readAsStringSync())
              .map((hit) => hit.group(1)!)
              .toList(),
        );
      })
      .toList();

  for (final (prefix, allowedDir) in const [
    ('package:ditto_live/', 'lib/data/ditto/'),
    ('package:flutter_local_notifications/', 'lib/platform/notifications/'),
    ('package:path_provider/', 'lib/app/bootstrap/'),
    ('package:share_plus/', 'lib/platform/backup/'),
    ('package:file_picker/', 'lib/platform/backup/'),
    ('package:tray_manager/', 'lib/platform/tray/'),
    ('package:window_manager/', 'lib/platform/tray/'),
  ]) {
    test('$prefix stays inside $allowedDir', () {
      final offenders = [
        for (final source in sources)
          if (source.imports.any((uri) => uri.startsWith(prefix))) source.path,
      ];
      expect(
        offenders,
        everyElement(
          predicate<String>(
            (path) => _isUnder(path, allowedDir.replaceAll(RegExp(r'/$'), '')),
            'is under $allowedDir',
          ),
        ),
        reason: offenders.join(', '),
      );
    });
  }

  test('domain does not import Flutter UI', () {
    final offenders = [
      for (final source in sources)
        if (_isUnder(source.path, 'lib/domain') &&
            source.imports.any(_isFlutterUi))
          source.path,
    ];
    expect(offenders, isEmpty, reason: offenders.join(', '));
  });

  test('pure layers stay free of UI, routing, and app shells', () {
    const roots = ['lib/core', 'lib/domain', 'lib/application', 'lib/data'];
    final offenders = [
      for (final source in sources)
        if (roots.any((root) => _isUnder(source.path, root)) &&
            !_isUnder(source.path, 'lib/data/ditto') &&
            source.imports.any(_isShellDependency))
          '${source.path} -> ${source.imports.where(_isShellDependency).join(', ')}',
    ];
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('layer directories reserved by the architecture exist', () {
    const directories = [
      'lib/data/ditto',
      'lib/platform/notifications',
      'lib/domain',
    ];
    for (final directory in directories) {
      expect(Directory(directory).existsSync(), isTrue, reason: directory);
    }
  });
}

bool _isUnder(String path, String directory) {
  final normalized = path.replaceAll('\\', '/');
  final dir = directory.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
  return normalized == dir ||
      normalized.startsWith('$dir/') ||
      normalized.contains('/$dir/');
}

bool _isFlutterUi(String uri) {
  return uri == 'dart:ui' ||
      uri.startsWith('dart:ui/') ||
      uri.startsWith('package:flutter/') ||
      uri.startsWith('package:material_ui/') ||
      uri.startsWith('package:cupertino_ui/');
}

bool _isShellDependency(String uri) {
  return _isFlutterUi(uri) ||
      uri.startsWith('package:flutter_riverpod/') ||
      uri.startsWith('package:riverpod/') ||
      uri.startsWith('package:go_router/') ||
      uri.startsWith('package:studyflow/app/') ||
      uri.startsWith('package:studyflow/features/') ||
      uri.startsWith('package:studyflow/platform/');
}

final _importPattern = RegExp(
  '''^\\s*(?:import|export)\\s+['"]([^'"]+)['"]''',
  multiLine: true,
);
