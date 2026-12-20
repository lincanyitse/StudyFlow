import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/bootstrap.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/bootstrap/studyflow_root.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';

void main() {
  testWidgets('StudyFlowRoot boots with a root ProviderScope on mobile', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [companionModeProvider.overrideWithValue(false)],
        child: StudyFlowRoot(
          enableSystemIntegrations: false,
          bootstrapper: () async => BootstrapReady(
            repository: MemoryStudyRepository(),
            settings: const LocalSettings(deviceId: 'device-root-test'),
            directory: Directory.systemTemp,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('今日'), findsWidgets);
    expect(find.text('今天还没有安排'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StudyFlowRoot boots the Windows companion shell', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [companionModeProvider.overrideWithValue(true)],
        child: StudyFlowRoot(
          enableSystemIntegrations: false,
          bootstrapper: () async => BootstrapReady(
            repository: MemoryStudyRepository(),
            settings: const LocalSettings(deviceId: 'device-root-test'),
            directory: Directory.systemTemp,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('StudyFlow'), findsOneWidget);
    expect(find.text('关闭窗口会最小化到右下角托盘'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
