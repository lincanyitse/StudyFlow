import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/plans/plan_import.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

import '../../support/unwrap.dart';

T unwrapPlan<T>(Result<T, PlanImportFailure> result) =>
    unwrapOrFail(result, (error) => error.displayMessage);

void main() {
  group('Markdown plan parsing', () {
    test('parses frontmatter, inline attributes, sub-items, and BOM/CRLF', () {
      const raw =
          '\uFEFF---\r\n'
          'title: 14 天商务沟通与个人营销训练\r\n'
          'description: 从技术开发者到技术服务提供者\r\n'
          'startDate: 2026-12-21\r\n'
          'reminderTime: "20:00"\r\n'
          'weeklyTargetMinutes: 350\r\n'
          '---\r\n'
          '# 备用标题\r\n'
          '- [ ] Day 1 · 自我介绍｜时长：50m｜提醒：19:30｜优先级：高｜产出：个人介绍 V1\r\n'
          '  - 录音三次并回听\r\n'
          '- [x] Day 2 · 已完成项\r\n'
          '- [ ] Day 3 · 口头表达 | 50 | 产出：项目脱稿录音\r\n';

      final draft = unwrapPlan(
        PlanImportParser.parse(
          fileName: 'plan.md',
          bytes: Uint8List.fromList(utf8.encode(raw)),
        ),
      );

      expect(draft.title, '14 天商务沟通与个人营销训练');
      expect(draft.description, '从技术开发者到技术服务提供者');
      expect(draft.anchorDate, const LocalDate(2026, 12, 21));
      expect(draft.weeklyTargetMinutes, 350);
      expect(draft.defaultReminderTime, const LocalTime(20, 0));
      expect(draft.warnings, ['已跳过 1 条已完成任务']);
      expect(draft.tasks, hasLength(2));

      final first = draft.tasks.first;
      expect(first.title, 'Day 1 · 自我介绍（产出：个人介绍 V1；录音三次并回听）');
      expect(first.dayOffset, 0);
      expect(first.estimatedMinutes, 50);
      expect(first.priority, TaskPriority.high);
      expect(first.reminderTime, const LocalTime(19, 30));

      final third = draft.tasks.last;
      expect(third.dayOffset, 2);
      expect(third.estimatedMinutes, 50);
      expect(
        draft.plannedDateFor(third, draft.anchorDate!),
        const LocalDate(2026, 12, 23),
      );
    });

    test('falls back to heading title and shifts explicit dates by anchor', () {
      const raw =
          '# 阶段冲刺\n'
          '这是一段简介。\n\n'
          '- [ ] 2026-12-25 · 阶段测试\n'
          '- [ ] 2027-01-03 · 综合模拟\n';
      final draft = unwrapPlan(PlanImportParser.parseMarkdownText(raw));

      expect(draft.title, '阶段冲刺');
      expect(draft.description, '这是一段简介。');
      expect(draft.anchorDate, const LocalDate(2026, 12, 25));
      expect(draft.tasks.first.dayOffset, 0);
      expect(draft.tasks.last.dayOffset, 9);
      expect(
        draft.plannedDateFor(draft.tasks.last, const LocalDate(2027, 2, 1)),
        const LocalDate(2027, 2, 10),
      );
    });

    test('reports line numbers for invalid time, minutes, and empty tasks', () {
      for (final (body, expectedLine) in const [
        ('- [ ] Day 1 · 自我介绍｜提醒：25:00', 1),
        ('- [ ] 正常\n- [ ] Day 2 · 逻辑表达｜时长：0', 2),
        ('- [ ] 正常\n- [ ] ｜时长：50m', 2),
        ('- [ ] 正常\n- [ ] Day 2 · 测试｜未知键：值', 2),
      ]) {
        final result = PlanImportParser.parseMarkdownText(body);
        final error =
            (result as Failure<PlanImportDraft, PlanImportFailure>).error;
        expect(error.line, expectedLine, reason: body);
        expect(error.displayMessage, startsWith('第 $expectedLine 行：'));
      }
    });

    test(
      'rejects empty task lists, unclosed frontmatter, and non-UTF8 bytes',
      () {
        expect(
          PlanImportParser.parseMarkdownText('# 只有标题\n没有任务'),
          isA<Failure<PlanImportDraft, PlanImportFailure>>(),
        );
        expect(
          PlanImportParser.parseMarkdownText('---\ntitle: 未闭合\n- [ ] A'),
          isA<Failure<PlanImportDraft, PlanImportFailure>>(),
        );
        expect(
          PlanImportParser.parse(
            fileName: 'bad.md',
            bytes: Uint8List.fromList([0xFF, 0xFE, 0x00]),
          ),
          isA<Failure<PlanImportDraft, PlanImportFailure>>(),
        );
      },
    );
  });

  group('CSV plan parsing', () {
    test('imports the existing 14-day check-in CSV without modification', () {
      const csv =
          'Day,主题,核心任务,成果,完成状态,复盘备注\n'
          '1,自我介绍,完成30秒和1分钟自我介绍,个人介绍V1,未开始,\n'
          '2,逻辑表达,完成至少3份技术通俗解释,技术解释练习,未开始,\n'
          '3,口头表达,完成2分钟项目脱稿介绍,录音与复盘,已完成,已录音\n';
      final draft = unwrapPlan(
        PlanImportParser.parse(
          fileName: '独阋_14天商务沟通与个人营销训练计划.zip.csv',
          bytes: Uint8List.fromList(utf8.encode(csv)),
        ),
      );

      expect(draft.title, '独阋_14天商务沟通与个人营销训练计划.zip');
      expect(draft.tasks, hasLength(3));
      expect(draft.tasks.first.title, '自我介绍：完成30秒和1分钟自我介绍（产出：个人介绍V1）');
      expect(draft.tasks.first.dayOffset, 0);
      expect(draft.tasks[2].dayOffset, 2);
      expect(draft.defaultReminderTime, isNull);
    });

    test('supports English headers, quoted commas, and explicit dates', () {
      const csv =
          'date,title,minutes,reminder_time,priority,deliverable\n'
          '2026-12-21,"写方案, 含报价",45,20:00,high,"1 页说明"\n'
          '2026-12-23,模拟沟通,60,,normal,\n';
      final draft = unwrapPlan(
        PlanImportParser.parseCsvText(csv, fallbackTitle: '商务训练'),
      );

      expect(draft.anchorDate, const LocalDate(2026, 12, 21));
      expect(draft.tasks.first.title, '写方案, 含报价（产出：1 页说明）');
      expect(draft.tasks.first.priority, TaskPriority.high);
      expect(draft.tasks.first.reminderTime, const LocalTime(20, 0));
      expect(draft.tasks.last.dayOffset, 2);
    });

    test('rejects missing title column and unclosed quotes with line info', () {
      expect(
        PlanImportParser.parseCsvText('Day,minutes\n1,30'),
        isA<Failure<PlanImportDraft, PlanImportFailure>>(),
      );
      final bad = PlanImportParser.parseCsvText('Day,主题\n1,"未闭合');
      final error = (bad as Failure<PlanImportDraft, PlanImportFailure>).error;
      expect(error.line, 2);
    });
  });

  group('ZIP plan package parsing', () {
    test('prefers plan.md, merges reference docs, and warns on binaries', () {
      final bytes = _zip({
        'plan.md':
            '---\ntitle: 14 天训练\nstartDate: 2026-12-21\nreminderTime: "20:00"\n---\n'
            '- [ ] Day 1 · 自我介绍\n- [ ] Day 2 · 需求分析\n',
        '14天打卡表.csv': 'Day,主题\n1,旧表\n',
        '客户沟通话术模板.md': '# 话术\n先复述再确认。',
        'assets/icon.png': [0x89, 0x50, 0x4E, 0x47],
        '__MACOSX/plan.md': '- [ ] junk',
      });

      final draft = unwrapPlan(
        PlanImportParser.parse(fileName: '独阋训练包.zip', bytes: bytes),
      );
      expect(draft.title, '14 天训练');
      expect(draft.tasks, hasLength(2));
      expect(draft.description, contains('## 附件：客户沟通话术模板.md'));
      expect(draft.description, contains('先复述再确认。'));
      expect(draft.description, contains('## 附件：14天打卡表.csv'));
      expect(draft.warnings, contains('已忽略 1 个非文本文件'));
    });

    test('auto-detects the check-in CSV when no plan.md exists', () {
      final bytes = _zip({
        '14天打卡表.csv': 'Day,主题,核心任务,成果\n1,自我介绍,写介绍,V1\n2,逻辑表达,写解释,3 份\n',
        '每日训练记录模板.md': '# 每日训练记录\n',
      });
      final draft = unwrapPlan(
        PlanImportParser.parse(
          fileName: '独阋_14天商务沟通与个人营销训练计划.zip',
          bytes: bytes,
        ),
      );
      expect(draft.title, '独阋_14天商务沟通与个人营销训练计划');
      expect(draft.tasks, hasLength(2));
      expect(draft.description, contains('## 附件：每日训练记录模板.md'));
    });

    test('rejects ambiguous entries, zip-slip paths, and nested zips', () {
      final ambiguous = _zip({'a.md': '- [ ] A\n', 'b.md': '- [ ] B\n'});
      expect(
        PlanImportParser.parse(fileName: 'a.zip', bytes: ambiguous),
        isA<Failure<PlanImportDraft, PlanImportFailure>>(),
      );

      final slip = _zip({'../evil.md': '- [ ] A\n', 'plan.md': '- [ ] B\n'});
      final slipResult = PlanImportParser.parse(
        fileName: 'slip.zip',
        bytes: slip,
      );
      expect(
        ((slipResult as Failure<PlanImportDraft, PlanImportFailure>).error)
            .message,
        contains('不安全路径'),
      );

      final nested = _zip({
        'plan.md': '- [ ] A\n',
        'inner.zip': [1, 2, 3],
      });
      expect(
        PlanImportParser.parse(fileName: 'n.zip', bytes: nested),
        isA<Failure<PlanImportDraft, PlanImportFailure>>(),
      );
    });
  });
}

Uint8List _zip(Map<String, Object> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final data = switch (entry.value) {
      String text => utf8.encode(text),
      List<int> bytes => bytes,
      _ => throw ArgumentError(entry.key),
    };
    archive.addFile(ArchiveFile(entry.key, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
