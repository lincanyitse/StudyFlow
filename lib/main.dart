import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:studyflow/app/bootstrap/studyflow_root.dart';

void _logError(String label, Object error, StackTrace? stack) {
  try {
    final temp = Platform.environment['TEMP'] ?? 'C:\\Temp';
    File('$temp\\studyflow_flutter_error.log').writeAsStringSync(
      '$label: $error\n$stack\n\n',
      mode: FileMode.append,
      flush: true,
    );
  } on Object {
    // Diagnostic only.
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    _logError('FLUTTER', details.exception, details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _logError('PLATFORM', error, stack);
    return false;
  };
  runApp(const StudyFlowRoot());
}
