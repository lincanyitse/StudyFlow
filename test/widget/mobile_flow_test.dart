import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/bootstrap/studyflow_app.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/application/services/backup_file_gateway.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';

void main() {
  testWidgets('phone flow creates, completes, reviews, and restores', (
    tester,
  ) async {
    final gateway = MemoryBackupFileGateway();
    final vault = MemoryBackupVault();
    await _pump(tester, gateway: gateway, vault: vault);

    await tester.tap(find.byKey(const Key('empty-add-task')));
    await tester.pumpAndSettle();
    expect(find.textContaining('授权系统通知后可在后台送达'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('task-title')), '精听');
    await tester.tap(find.byKey(const Key('save-task')));
    await tester.pumpAndSettle();
    expect(find.text('精听'), findsOneWidget);

    await tester.tap(find.byTooltip('完成任务'));
    await tester.pumpAndSettle();
    expect(find.text('已完成 1 / 1 项'), findsOneWidget);

    await tester.tap(find.byTooltip('撤销完成'));
    await tester.pumpAndSettle();
    expect(find.text('已完成 0 / 1 项'), findsOneWidget);

    await tester.tap(find.text('精听'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('record-minutes')), '25');
    await tester.tap(find.byKey(const Key('save-record')));
    await tester.pumpAndSettle();
    expect(find.textContaining('25 分钟'), findsWidgets);

    await tester.tap(find.byKey(AppSection.knowledge.navKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('empty-add-card')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-front')), 'volatile');
    await tester.enterText(find.byKey(const Key('card-back')), '可见性');
    await tester.tap(find.byKey(const Key('save-card')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-search')), 'vola');
    await tester.pump();
    expect(find.text('volatile'), findsOneWidget);

    await tester.tap(find.byKey(AppSection.review.navKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-review')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reveal-answer')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('记得'));
    await tester.pumpAndSettle();
    expect(find.text('这一轮复习完成了'), findsOneWidget);

    await tester.tap(find.byKey(AppSection.moreNavKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AppSection.settings.navKey));
    await tester.pumpAndSettle();
    expect(find.text('提醒总开关'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('export-backup')));
    await tester.tap(find.byKey(const Key('export-backup')));
    await tester.pumpAndSettle();
    expect(gateway.shared, isNotNull);

    gateway.nextPick = gateway.shared;
    await tester.ensureVisible(find.byKey(const Key('import-backup')));
    await tester.tap(find.byKey(const Key('import-backup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-restore')));
    await tester.pumpAndSettle();
    expect(vault.kept, isNotEmpty);

    ScaffoldMessenger.of(
      tester.element(find.byKey(AppSection.settings.pageKey)),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('clear-data')));
    await tester.tap(find.byKey(const Key('clear-data')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AppSection.today.navKey));
    await tester.pumpAndSettle();
    expect(find.text('今天还没有安排'), findsOneWidget);
  });

  testWidgets('compact text and dark theme do not overflow', (tester) async {
    await _pump(tester, size: const Size(360, 800), textScale: 1.3, dark: true);
    expect(find.text('本机运行正常'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(AppSection.moreNavKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AppSection.settings.navKey));
    await tester.pumpAndSettle();
    expect(find.byKey(AppSection.syncStatusKey), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(AppSection.plans.navKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本周'));
    await tester.pumpAndSettle();
    expect(find.text('本周安排'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('plans week view and in-app reminder banner work', (
    tester,
  ) async {
    final clock = FixedClock(DateTime.utc(2026, 12, 20, 1, 59, 30));
    await _pump(tester, clock: clock);

    await tester.tap(find.byKey(const Key('empty-add-task')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-title')), '晨读');
    await tester.enterText(find.byKey(const Key('task-reminder')), '10:00');
    await tester.tap(find.byKey(const Key('save-task')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(AppSection.plans.navKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本周'));
    await tester.pumpAndSettle();

    expect(find.text('本周安排'), findsOneWidget);
    expect(find.text('2026-12-14 ～ 2026-12-20'), findsOneWidget);
    expect(find.text('今天 · 周日 12/20'), findsOneWidget);
    await tester.ensureVisible(find.text('晨读'));
    await tester.pumpAndSettle();
    expect(find.text('晨读'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const Key('week-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('week-next')));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-21 ～ 2026-12-27'), findsOneWidget);
    await tester.tap(find.byKey(const Key('week-current')));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-14 ～ 2026-12-20'), findsOneWidget);

    clock.instant = DateTime.utc(2026, 12, 20, 2, 0, 5);
    await tester.pump(const Duration(seconds: 31));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('reminder-snackbar')), findsOneWidget);
    expect(find.text('提醒：晨读'), findsOneWidget);
    await tester.pumpAndSettle();
  });
}

Future<void> _pump(
  WidgetTester tester, {
  MemoryBackupFileGateway? gateway,
  MemoryBackupVault? vault,
  FixedClock? clock,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final repository = MemoryStudyRepository();
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        companionModeProvider.overrideWithValue(false),
        clockProvider.overrideWithValue(
          clock ?? FixedClock(DateTime.utc(2026, 12, 18, 1)),
        ),
        studyRepositoryProvider.overrideWith((ref) => repository),
        idGeneratorProvider.overrideWith((ref) => SequenceIdGenerator()),
        zoneIdProvider.overrideWith((ref) => ZoneId('Asia/Shanghai')),
        localSettingsProvider.overrideWith(
          () => LocalSettingsController(
            initial: LocalSettings(
              deviceId: 'device-test',
              theme: dark ? ThemePreference.dark : ThemePreference.system,
            ),
          ),
        ),
        if (gateway != null)
          backupGatewayProvider.overrideWith((ref) => gateway),
        if (vault != null) backupVaultProvider.overrideWith((ref) => vault),
      ],
      child: const StudyFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}
