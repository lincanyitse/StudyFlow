import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studyflow/app/bootstrap/bootstrap.dart';
import 'package:studyflow/app/bootstrap/studyflow_app.dart';

void main() {
  bootstrap();
  runApp(const ProviderScope(child: StudyFlowApp()));
}
