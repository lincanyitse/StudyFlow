import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/bootstrap/studyflow_app.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';

void main() {
  testWidgets('companion shell shows calendar, reminders, and settings', (
    tester,
  ) async {
    await _pumpCompanion(tester);

    expect(find.text('StudyFlow'), findsOneWidget);
    expect(find.text('本周'), findsWidgets);
    expect(find.text('今天 · 周日 12/20'), findsOneWidget);

    await tester.tap(find.text('提醒'));
    await tester.pumpAndSettle();
    expect(find.text('本机提醒总开关'), findsOneWidget);
    expect(find.text('即将到来的提醒'), findsNothing);
    expect(find.textContaining('未来 14 天暂无提醒'), findsOneWidget);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('导出备份'), findsOneWidget);
    expect(find.text('从备份恢复'), findsOneWidget);
    expect(find.text('清空本地数据'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('companion shell does not overflow at 360px with large text', (
    tester,
  ) async {
    await _pumpCompanion(
      tester,
      size: const Size(360, 800),
      textScale: 1.3,
      dark: true,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('提醒'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('companion shell fits 175% DPI scaling with large text', (
    tester,
  ) async {
    await _pumpCompanion(
      tester,
      size: const Size(420, 680),
      devicePixelRatio: 1.75,
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('week-prev')), findsOneWidget);
    expect(find.byKey(const Key('week-current')), findsOneWidget);
    expect(find.byKey(const Key('week-next')), findsOneWidget);

    await tester.tap(find.text('提醒'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpCompanion(
  WidgetTester tester, {
  Size size = const Size(420, 680),
  double devicePixelRatio = 1,
  double textScale = 1,
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = devicePixelRatio;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final repository = MemoryStudyRepository();
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        companionModeProvider.overrideWithValue(true),
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 20, 1)),
        ),
        studyRepositoryProvider.overrideWith((ref) => repository),
        idGeneratorProvider.overrideWith((ref) => SequenceIdGenerator()),
        zoneIdProvider.overrideWith((ref) => ZoneId('Asia/Shanghai')),
        localSettingsProvider.overrideWith(
          () => LocalSettingsController(
            initial: LocalSettings(
              deviceId: 'device-companion',
              theme: dark ? ThemePreference.dark : ThemePreference.system,
            ),
          ),
        ),
      ],
      child: const StudyFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}
