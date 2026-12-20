import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/bootstrap/studyflow_app.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';

void main() {
  testWidgets('desktop shows every section in the sidebar', (tester) async {
    await _pumpAt(tester, const Size(1280, 800));

    expect(
      tester.getSize(find.byKey(AppSection.sidebarKey)).width,
      StudyFlowTokens.sidebarWidth,
    );
    for (final section in AppSection.values) {
      expect(find.byKey(section.navKey), findsOneWidget);
    }
    expect(find.byKey(AppSection.moreNavKey), findsNothing);
    expect(find.text('本机运行正常'), findsOneWidget);
    expect(find.byKey(AppSection.today.pageKey), findsOneWidget);

    await tester.tap(find.byKey(AppSection.plans.navKey));
    await tester.pumpAndSettle();

    expect(find.byKey(AppSection.plans.pageKey), findsOneWidget);
    expect(find.text('还没有学习目标'), findsOneWidget);
  });

  testWidgets('tablet keeps the six sections in a narrow sidebar', (
    tester,
  ) async {
    await _pumpAt(tester, const Size(800, 800));

    expect(
      tester.getSize(find.byKey(AppSection.sidebarKey)).width,
      StudyFlowTokens.narrowSidebarWidth,
    );
    for (final section in AppSection.values) {
      expect(find.byKey(section.navKey), findsOneWidget);
    }
    expect(find.byKey(AppSection.moreNavKey), findsNothing);
  });

  testWidgets('phone hides statistics and settings behind more', (
    tester,
  ) async {
    await _pumpAt(tester, const Size(390, 800));

    expect(find.byKey(AppSection.sidebarKey), findsNothing);
    for (final section in AppSection.values) {
      final visible = section.showInMobileBar ? findsOneWidget : findsNothing;
      expect(find.byKey(section.navKey), visible);
    }
    expect(find.byKey(AppSection.moreNavKey), findsOneWidget);
    expect(find.text('本机运行正常'), findsNothing);

    await tester.tap(find.byKey(AppSection.moreNavKey));
    await tester.pumpAndSettle();

    expect(find.byKey(AppSection.insights.navKey), findsOneWidget);
    expect(find.byKey(AppSection.settings.navKey), findsOneWidget);

    await tester.tap(find.byKey(AppSection.settings.navKey));
    await tester.pumpAndSettle();

    expect(find.byKey(AppSection.settings.pageKey), findsOneWidget);
    expect(find.text('提醒总开关'), findsOneWidget);
    expect(find.byKey(AppSection.syncStatusKey), findsOneWidget);
  });
}

Future<void> _pumpAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [companionModeProvider.overrideWithValue(false)],
      child: const StudyFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}
