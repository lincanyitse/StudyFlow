import 'package:studyflow/application/services/sync_status.dart';

/// The only place a future sync engine has to plug in.
abstract interface class SyncController {
  Stream<SyncStatus> get status;

  Future<void> start();

  Future<void> stop();
}

final class DisabledSyncController implements SyncController {
  @override
  Stream<SyncStatus> get status => Stream.value(SyncStatus.localHealthy);

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}
}
