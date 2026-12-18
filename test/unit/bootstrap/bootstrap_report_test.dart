import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/bootstrap.dart';

void main() {
  test('startup follows the architecture order and skips missing steps', () {
    final steps = BootstrapReport.initial.steps;
    expect(steps.map((step) => step.id).toList(), [
      'logging',
      'migration',
      'ditto',
      'profile',
      'notifications',
      'reminders',
      'sync',
      'present',
    ]);
    expect(steps.last.state, BootstrapStepState.ready);
    expect(
      steps.take(steps.length - 1).map((step) => step.state),
      everyElement(BootstrapStepState.skipped),
    );
    for (final step in steps) {
      expect(step.description.trim(), isNotEmpty);
      expect(step.reason.trim(), isNotEmpty);
    }
  });
}
