import 'dart:typed_data';

final class PickedPlanFile {
  const PickedPlanFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Picks a plan document (.md, .csv, .zip). Platform implementation stays in
/// lib/platform/backup/ so widget tests can supply bytes in memory.
abstract interface class PlanFileGateway {
  Future<PickedPlanFile?> pickPlan();
}

final class MemoryPlanFileGateway implements PlanFileGateway {
  PickedPlanFile? nextPick;
  var pickCount = 0;

  @override
  Future<PickedPlanFile?> pickPlan() async {
    pickCount += 1;
    return nextPick;
  }
}
