import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';

void main() {
  test('breakpoints match the UI guidelines', () {
    expect(layoutForWidth(719), StudyFlowLayout.mobile);
    expect(layoutForWidth(720), StudyFlowLayout.tablet);
    expect(layoutForWidth(1023), StudyFlowLayout.tablet);
    expect(layoutForWidth(1024), StudyFlowLayout.desktop);
  });
}
