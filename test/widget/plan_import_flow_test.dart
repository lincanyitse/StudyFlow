import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/bootstrap/studyflow_app.dart';
import 'package:studyflow/application/services/plan_file_gateway.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';

void main() {
  testWidgets('mobile imports pasted Markdown and opens the goal detail', (
    tester,
  ) async {
    final repository = await _pumpApp(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-plan')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('plan-paste-input')),
      '---\n'
      'title: 14 天商务沟通与个人营销训练\n'
      'startDate: 2026-12-21\n'
      'reminderTime: "20:00"\n'
      'weeklyTargetMinutes: 350\n'
      '---\n'
      '- [ ] Day 1 · 自我介绍｜时长：50m｜产出：个人介绍 V1\n'
      '- [ ] Day 2 · 逻辑表达｜时长：50m\n',
    );
    await tester.tap(find.byKey(const Key('parse-pasted-plan')));
    await tester.pumpAndSettle();

    expect(find.text('共 2 个任务 · 预计 100 分钟'), findsOneWidget);
    expect(find.text('2026-12-21'), findsWidgets);
    expect(find.text('20:00'), findsWidgets);

    await tester.tap(find.byKey(const Key('confirm-import-plan')));
    await tester.pumpAndSettle();

    expect(find.text('已导入 2 个任务、2 条提醒'), findsOneWidget);
    expect(find.text('Day 1 · 自我介绍（产出：个人介绍 V1）'), findsOneWidget);
    expect(find.text('Day 2 · 逻辑表达'), findsOneWidget);

    final snapshot = repository.read();
    expect(snapshot.goals.single.title, '14 天商务沟通与个人营销训练');
    expect(snapshot.goals.single.weeklyTargetMinutes, 350);
    expect(snapshot.tasks, hasLength(2));
    expect(snapshot.reminderRules, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile shows line-numbered errors and imports picked ZIP', (
    tester,
  ) async {
    final gateway = MemoryPlanFileGateway();
    final repository = await _pumpApp(tester, planGateway: gateway);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-plan')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('plan-paste-input')),
      '- [ ] 正常\n- [ ] Day 2 · 测试｜提醒：25:00',
    );
    await tester.tap(find.byKey(const Key('parse-pasted-plan')));
    await tester.pumpAndSettle();
    expect(find.textContaining('第 2 行：'), findsOneWidget);

    gateway.nextPick = PickedPlanFile(
      name: '独阋_14天商务沟通与个人营销训练计划.zip',
      bytes: _zip({
        'plan.md':
            '---\ntitle: 14 天训练\nstartDate: 2026-12-21\n---\n'
            '- [ ] Day 1 · 自我介绍\n- [ ] Day 2 · 需求分析\n',
        '话术模板.md': '# 话术模板\n先复述再确认。',
      }),
    );
    await tester.tap(find.byKey(const Key('pick-plan-file')));
    await tester.pumpAndSettle();

    expect(find.text('独阋_14天商务沟通与个人营销训练计划.zip'), findsOneWidget);
    expect(find.text('共 2 个任务 · 预计 60 分钟'), findsOneWidget);

    await tester.tap(find.byKey(const Key('plan-reminder-mode')).first);
    await tester.tap(find.text('不提醒'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('confirm-import-plan')));
    await tester.tap(find.byKey(const Key('confirm-import-plan')));
    await tester.pumpAndSettle();

    final snapshot = repository.read();
    expect(snapshot.goals.single.description, contains('## 附件：话术模板.md'));
    expect(snapshot.reminderRules, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile import sheet fits 360px with 1.3x text scale', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      size: const Size(360, 800),
      textScale: 1.3,
      dark: true,
    );

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-plan')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.byKey(const Key('plan-paste-input')),
      'Day,主题,核心任务,成果\n1,自我介绍,写介绍,V1\n2,逻辑表达,写解释,3 份\n',
    );
    await tester.tap(find.byKey(const Key('parse-pasted-plan')));
    await tester.pumpAndSettle();
    expect(find.text('共 2 个任务 · 预计 60 分钟'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Windows companion imports CSV without GoRouter', (tester) async {
    final gateway = MemoryPlanFileGateway()
      ..nextPick = PickedPlanFile(name: '14天打卡表.csv', bytes: _csvBytes);
    final repository = await _pumpApp(
      tester,
      companion: true,
      planGateway: gateway,
    );

    await tester.tap(find.byKey(const Key('companion-import-plan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pick-plan-file')));
    await tester.pumpAndSettle();

    expect(find.text('共 2 个任务 · 预计 60 分钟'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('confirm-import-plan')));
    await tester.tap(find.byKey(const Key('confirm-import-plan')));
    await tester.pumpAndSettle();

    expect(find.text('已导入 2 个任务、0 条提醒'), findsOneWidget);
    expect(find.textContaining('自我介绍：完成30秒和1分钟自我介绍'), findsOneWidget);
    expect(repository.read().tasks, hasLength(2));
    expect(tester.takeException(), isNull);
  });
}

Future<MemoryStudyRepository> _pumpApp(
  WidgetTester tester, {
  MemoryPlanFileGateway? planGateway,
  bool companion = false,
  Size size = const Size(412, 915),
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
        companionModeProvider.overrideWithValue(companion),
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 21, 1)),
        ),
        studyRepositoryProvider.overrideWith((ref) => repository),
        idGeneratorProvider.overrideWith((ref) => SequenceIdGenerator()),
        zoneIdProvider.overrideWith((ref) => ZoneId('Asia/Shanghai')),
        localSettingsProvider.overrideWith(
          () => LocalSettingsController(
            initial: LocalSettings(
              deviceId: 'device-import-test',
              theme: dark ? ThemePreference.dark : ThemePreference.system,
            ),
          ),
        ),
        if (planGateway != null)
          planFileGatewayProvider.overrideWith((ref) => planGateway),
      ],
      child: const StudyFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

Uint8List get _csvBytes => Uint8List.fromList(
  utf8.encode(
    'Day,主题,核心任务,成果,完成状态,复盘备注\n'
    '1,自我介绍,完成30秒和1分钟自我介绍,个人介绍V1,未开始,\n'
    '2,逻辑表达,完成至少3份技术通俗解释,技术解释练习,未开始,\n',
  ),
);

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final data = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
