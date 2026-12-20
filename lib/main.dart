import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:studyflow/app/bootstrap/studyflow_root.dart';

void _trace(String step) {
  try {
    final temp = Platform.environment['TEMP'] ?? 'C:\\Temp';
    File('$temp\\studyflow_boot.log')
        .writeAsStringSync('$step\n', flush: true, mode: FileMode.append);
  } on Object {
    // Diagnostic only.
  }
}

void main() {
  _trace('dart:main-enter');
  WidgetsFlutterBinding.ensureInitialized();
  _trace('dart:binding-ready');
  runApp(const StudyFlowRoot());
  _trace('dart:runApp-returned');
}
