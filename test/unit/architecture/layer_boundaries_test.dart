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
  ]) {
    test('$prefix stays inside $allowedDir', () {
      final offenders = [
        for (final source in sources)
          if (source.imports.any((uri) => uri.startsWith(prefix))) source.path,
      ];
      expect(
        offenders,
        everyElement(startsWith(allowedDir)),
        reason: offenders.join(', '),
      );
    });
  }

  test('domain does not import Flutter UI', () {
    final offenders = [
      for (final source in sources)
        if (source.path.startsWith('lib/domain/') &&
            source.imports.any(_isFlutterUi))
          source.path,
    ];
    expect(offenders, isEmpty, reason: offenders.join(', '));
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

bool _isFlutterUi(String uri) {
  return uri == 'dart:ui' ||
      uri.startsWith('dart:ui/') ||
      uri.startsWith('package:flutter/') ||
      uri.startsWith('package:material_ui/') ||
      uri.startsWith('package:cupertino_ui/');
}

final _importPattern = RegExp(
  '''^\\s*(?:import|export)\\s+['"]([^'"]+)['"]''',
  multiLine: true,
);
