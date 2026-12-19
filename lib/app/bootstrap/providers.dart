import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studyflow/application/services/sync_controller.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/application/use_cases/study_actions.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';
import 'package:studyflow/data/repositories/study_repository.dart';

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final idGeneratorProvider = Provider<IdGenerator>((ref) => UuidV7Generator());

final deviceIdProvider = Provider<String>((ref) => 'local-device');

final zoneIdProvider = Provider<ZoneId>((ref) => ZoneId('Asia/Shanghai'));

final studyRepositoryProvider = Provider<StudyRepository>((ref) {
  final repository = MemoryStudyRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

final studyActionsProvider = Provider<StudyActions>((ref) {
  return StudyActions(
    repository: ref.watch(studyRepositoryProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    deviceId: ref.watch(deviceIdProvider),
    zone: ref.watch(zoneIdProvider),
  );
});

final syncControllerProvider = Provider<SyncController>(
  (ref) => DisabledSyncController(),
);

/// The shell reads this provider and does not talk to a sync SDK.
///
/// Until a sync engine exists, the status stays on the local healthy state.
final syncStatusProvider = Provider<SyncStatus>(
  (ref) => SyncStatus.localHealthy,
);
