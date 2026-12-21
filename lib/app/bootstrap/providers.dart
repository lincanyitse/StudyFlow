import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studyflow/application/services/backup_file_gateway.dart';
import 'package:studyflow/application/services/in_process_reminder_scheduler.dart';
import 'package:studyflow/application/services/plan_file_gateway.dart';
import 'package:studyflow/application/services/reminder_coordinator.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/application/services/sync_controller.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/application/use_cases/plan_importer.dart';
import 'package:studyflow/application/use_cases/study_actions.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/platform_capabilities/platform_capabilities.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/projections/study_projections.dart';
import 'package:studyflow/data/repositories/file_study_repository.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/local_settings_store.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final idGeneratorProvider = Provider<IdGenerator>((ref) => UuidV7Generator());

final localSettingsProvider =
    NotifierProvider<LocalSettingsController, LocalSettings>(
      LocalSettingsController.new,
    );

class LocalSettingsController extends Notifier<LocalSettings> {
  LocalSettingsController({
    LocalSettingsStore? store,
    LocalSettings initial = const LocalSettings(deviceId: 'local-device'),
  }) : this._(store, initial);

  LocalSettingsController._(this._store, this._initial);

  final LocalSettingsStore? _store;
  final LocalSettings _initial;

  @override
  LocalSettings build() => _initial;
  void setTheme(ThemePreference theme) {
    if (theme == state.theme) {
      return;
    }
    state = state.copyWith(theme: theme);
    _store?.save(state);
  }

  void setRemindersEnabled(bool enabled) {
    if (enabled == state.remindersEnabled) {
      return;
    }
    state = state.copyWith(remindersEnabled: enabled);
    _store?.save(state);
  }
}

final deviceIdProvider = Provider<String>(
  (ref) => ref.watch(localSettingsProvider).deviceId,
);

final zoneIdProvider = Provider<ZoneId>((ref) => ZoneId('Asia/Shanghai'));

final studyRepositoryProvider = Provider<StudyRepository>((ref) {
  final repository = MemoryStudyRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

final durableStorageProvider = Provider<bool>(
  (ref) => ref.watch(studyRepositoryProvider) is FileStudyRepository,
);

final studyActionsProvider = Provider<StudyActions>((ref) {
  return StudyActions(
    repository: ref.watch(studyRepositoryProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    deviceId: ref.watch(deviceIdProvider),
    zone: ref.watch(zoneIdProvider),
  );
});

final planImporterProvider = Provider<PlanImporter>((ref) {
  return PlanImporter(actions: ref.watch(studyActionsProvider));
});

final planFileGatewayProvider = Provider<PlanFileGateway>(
  (ref) => MemoryPlanFileGateway(),
);

final syncControllerProvider = Provider<SyncController>(
  (ref) => DisabledSyncController(),
);

/// The shell reads this provider and does not talk to a sync SDK.
///
/// Until a sync engine exists, the status stays on the local healthy state.
final syncStatusProvider = Provider<SyncStatus>(
  (ref) => SyncStatus.localHealthy,
);

final backupGatewayProvider = Provider<BackupFileGateway>(
  (ref) => MemoryBackupFileGateway(),
);

final backupVaultProvider = Provider<BackupVault>((ref) => MemoryBackupVault());

/// Device-local reminder switch. Saving a rule does not schedule a notification.
final remindersEnabledProvider = Provider<bool>(
  (ref) => ref.watch(localSettingsProvider).remindersEnabled,
);

final platformCapabilitiesProvider = Provider<PlatformCapabilities>(
  (ref) => PlatformCapabilities.forOperatingSystem(Platform.operatingSystem),
);

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  final scheduler = InProcessReminderScheduler(
    clock: ref.watch(clockProvider),
    platform: ref.watch(platformCapabilitiesProvider),
  );
  ref.onDispose(scheduler.dispose);
  return scheduler;
});

final reminderCoordinatorProvider = Provider<ReminderCoordinator>((ref) {
  final coordinator = ReminderCoordinator(
    scheduler: ref.watch(reminderSchedulerProvider),
    repository: ref.watch(studyRepositoryProvider),
    clock: ref.watch(clockProvider),
    enabled: ref.read(remindersEnabledProvider),
  );
  ref.listen<bool>(remindersEnabledProvider, (_, enabled) {
    coordinator.setEnabled(enabled);
  });
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

final upcomingRemindersProvider = Provider<List<ReminderOccurrence>>((ref) {
  ref.watch(studySnapshotProvider);
  ref.watch(nowProvider);
  ref.watch(remindersEnabledProvider);
  return ref.watch(reminderCoordinatorProvider).upcoming(limit: 50);
});

final reminderFiresProvider = StreamProvider<ReminderOccurrence>((ref) {
  return ref.watch(reminderCoordinatorProvider).fires;
});

final reminderCapabilitiesProvider = FutureProvider<ReminderCapabilities>((
  ref,
) {
  return ref.watch(reminderSchedulerProvider).getCapabilities();
});

/// Windows runs as a tray companion (calendar, reminders, settings) instead
/// of the full six-section shell. Overridable in widget tests.
final companionModeProvider = Provider<bool>((ref) => Platform.isWindows);

final weekStartProvider = NotifierProvider<WeekStartController, LocalDate>(
  WeekStartController.new,
);

class WeekStartController extends Notifier<LocalDate> {
  @override
  LocalDate build() => mondayOf(ref.watch(todayProvider));

  void previousWeek() => state = state.addDays(-7);

  void nextWeek() => state = state.addDays(7);

  void resetToCurrent() => state = mondayOf(ref.read(todayProvider));
}

final studySnapshotProvider = StreamProvider<StudySnapshot>((ref) {
  return ref.watch(studyRepositoryProvider).watch();
});

/// Refreshes every minute and whenever the app returns to the foreground,
/// so "today" does not stay on yesterday.
final nowProvider = NotifierProvider<NowController, DateTime>(
  NowController.new,
);

/// Only notifies dependents when the local calendar date actually changes.
final todayProvider = Provider<LocalDate>((ref) {
  return ref.watch(zoneIdProvider).localDate(ref.watch(nowProvider));
});

class NowController extends Notifier<DateTime> {
  Timer? _timer;
  AppLifecycleListener? _lifecycle;

  @override
  DateTime build() {
    final clock = ref.watch(clockProvider);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      state = clock.now();
    });
    _lifecycle = AppLifecycleListener(
      onResume: () => state = ref.read(clockProvider).now(),
    );
    ref.onDispose(() {
      _timer?.cancel();
      _lifecycle?.dispose();
    });
    return clock.now();
  }
}
