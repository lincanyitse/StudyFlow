import 'package:studyflow/application/use_cases/study_actions.dart';
import 'package:studyflow/application/use_cases/study_failure.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';

import 'unwrap.dart';

final class StudyHarness {
  StudyHarness({String deviceId = 'device-a'})
    : deviceId = deviceId,
      clock = FixedClock(DateTime.utc(2026, 12, 18, 1)),
      zone = ZoneId('Asia/Shanghai'),
      repository = MemoryStudyRepository() {
    actions = StudyActions(
      repository: repository,
      clock: clock,
      ids: SequenceIdGenerator(prefix: deviceId),
      deviceId: deviceId,
      zone: zone,
    );
  }

  final String deviceId;
  final FixedClock clock;
  final ZoneId zone;
  final MemoryStudyRepository repository;
  late final StudyActions actions;

  void tick() {
    clock.instant = clock.instant.add(const Duration(seconds: 1));
  }
}

T valueOf<T>(Result<T, StudyFailure> result) {
  return unwrapOrFail(result, (error) => error.message);
}
