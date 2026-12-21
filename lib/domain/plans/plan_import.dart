import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

enum PlanReminderMode { fromFile, uniform, none }

final class PlanImportFailure {
  const PlanImportFailure(this.message, {this.line});

  final String message;
  final int? line;

  String get displayMessage => line == null ? message : '第 $line 行：$message';

  @override
  String toString() => displayMessage;
}

final class PlanTaskDraft {
  const PlanTaskDraft({
    required this.title,
    required this.dayOffset,
    required this.estimatedMinutes,
    required this.priority,
    required this.sourceLine,
    this.reminderTime,
    this.deliverable = '',
  });

  /// Full task title (including any deliverable suffix), at most 120 chars.
  final String title;
  final int dayOffset;
  final int estimatedMinutes;
  final TaskPriority priority;
  final LocalTime? reminderTime;
  final String deliverable;
  final int sourceLine;
}

final class PlanImportDraft {
  const PlanImportDraft({
    required this.title,
    required this.description,
    required this.anchorDate,
    required this.weeklyTargetMinutes,
    required this.defaultReminderTime,
    required this.tasks,
    required this.warnings,
  });

  final String title;
  final String description;

  /// File startDate or earliest explicit date; preview defaults to this.
  final LocalDate? anchorDate;
  final int? weeklyTargetMinutes;
  final LocalTime? defaultReminderTime;
  final List<PlanTaskDraft> tasks;
  final List<String> warnings;

  int get totalMinutes =>
      tasks.fold(0, (sum, task) => sum + task.estimatedMinutes);

  LocalDate resolveStartDate(LocalDate fallback) => anchorDate ?? fallback;

  LocalDate plannedDateFor(PlanTaskDraft task, LocalDate startDate) {
    return startDate.addDays(task.dayOffset);
  }

  LocalTime? reminderTimeFor(
    PlanTaskDraft task, {
    required PlanReminderMode mode,
    LocalTime? uniformTime,
  }) {
    return switch (mode) {
      PlanReminderMode.none => null,
      PlanReminderMode.uniform => uniformTime ?? defaultReminderTime,
      PlanReminderMode.fromFile => task.reminderTime ?? defaultReminderTime,
    };
  }

  PlanImportDraft withAttachments(
    String attachments,
    List<String> extraWarnings,
  ) {
    final combined = [
      if (description.trim().isNotEmpty) description.trim(),
      if (attachments.trim().isNotEmpty) attachments.trim(),
    ].join('\n\n');
    final capped = combined.length <= PlanImportParser.maxDescriptionChars
        ? combined
        : combined.substring(0, PlanImportParser.maxDescriptionChars);
    return PlanImportDraft(
      title: title,
      description: capped,
      anchorDate: anchorDate,
      weeklyTargetMinutes: weeklyTargetMinutes,
      defaultReminderTime: defaultReminderTime,
      tasks: tasks,
      warnings: [
        ...warnings,
        ...extraWarnings,
        if (combined.length > PlanImportParser.maxDescriptionChars)
          '参考文档过长，已截断',
      ],
    );
  }
}

/// Parses StudyFlow plan files (.md, .csv, .zip) without any Flutter or I/O
/// dependencies. Format rules live in docs/docs/12-plan-import-spec.md.
abstract final class PlanImportParser {
  static const maxFileBytes = 256 * 1024;
  static const maxZipBytes = 2 * 1024 * 1024;
  static const maxZipEntries = 50;
  static const maxTasks = 200;
  static const maxTitleLength = 120;
  static const maxDescriptionChars = 64000;
  static const defaultMinutes = 30;

  static Result<PlanImportDraft, PlanImportFailure> parse({
    required String fileName,
    required Uint8List bytes,
  }) {
    if (bytes.isEmpty) {
      return const Failure(PlanImportFailure('文件为空'));
    }
    final extension = _extensionOf(fileName);
    final fallbackTitle = _baseName(fileName);
    if (extension == 'zip') {
      if (bytes.length > maxZipBytes) {
        return const Failure(PlanImportFailure('压缩包不能超过 2 MB'));
      }
      return _parseZip(bytes, fallbackTitle: fallbackTitle);
    }
    if (bytes.length > maxFileBytes) {
      return const Failure(PlanImportFailure('文件不能超过 256 KB'));
    }
    final decoded = _decodeUtf8(bytes);
    if (decoded case Failure(:final error)) {
      return Failure(error);
    }
    final text = (decoded as Success<String, PlanImportFailure>).value;
    return switch (extension) {
      'md' ||
      'markdown' => parseMarkdownText(text, fallbackTitle: fallbackTitle),
      'csv' => parseCsvText(text, fallbackTitle: fallbackTitle),
      _ => const Failure(PlanImportFailure('仅支持 .md、.csv 或 .zip 计划文件')),
    };
  }

  static Result<PlanImportDraft, PlanImportFailure> parseMarkdownText(
    String rawText, {
    String? fallbackTitle,
  }) {
    if (rawText.length > maxFileBytes) {
      return const Failure(PlanImportFailure('文件不能超过 256 KB'));
    }
    final text = _normalizeText(rawText);
    final lines = text.split('\n');
    var index = 0;
    final meta = <String, String>{};

    if (lines.isNotEmpty && lines.first.trim() == '---') {
      var cursor = 1;
      var closed = false;
      for (; cursor < lines.length; cursor++) {
        final line = lines[cursor].trim();
        if (line == '---') {
          closed = true;
          break;
        }
        if (line.isEmpty || line.startsWith('#')) {
          continue;
        }
        final split = _splitKeyValue(line);
        if (split == null) {
          return Failure(
            PlanImportFailure('元信息格式应为 key: value', line: cursor + 1),
          );
        }
        meta[split.$1.toLowerCase()] = _unquote(split.$2);
      }
      if (!closed) {
        return const Failure(PlanImportFailure('元信息缺少结束的 ---'));
      }
      index = cursor + 1;
    }

    final anchorDate = _parseOptionalDate(meta['startdate'], 'startDate');
    if (anchorDate case Failure(:final error)) {
      return Failure(error);
    }
    final defaultReminder = _parseOptionalTime(
      meta['remindertime'],
      'reminderTime',
    );
    if (defaultReminder case Failure(:final error)) {
      return Failure(error);
    }
    final weeklyMinutes = _parseOptionalMinutes(
      meta['weeklytargetminutes'],
      'weeklyTargetMinutes',
      allowZero: true,
    );
    if (weeklyMinutes case Failure(:final error)) {
      return Failure(error);
    }

    String? headingTitle;
    final introLines = <String>[];
    final rawTasks = <_RawTask>[];
    _RawTask? current;
    var skippedCompleted = 0;

    for (var i = index; i < lines.length; i++) {
      final lineNumber = i + 1;
      final line = lines[i];
      final heading = RegExp(r'^#\s+(.+)$').firstMatch(line);
      if (heading != null) {
        headingTitle ??= heading.group(1)!.trim();
        current = null;
        continue;
      }
      final checkbox = RegExp(r'^(\s*)- \[([ xX])\]\s*(.*)$').firstMatch(line);
      if (checkbox != null) {
        final indent = checkbox.group(1)!;
        final checked = checkbox.group(2)!.toLowerCase() == 'x';
        final content = checkbox.group(3)!.trim();
        if (indent.isEmpty) {
          current = null;
          if (checked) {
            skippedCompleted += 1;
            continue;
          }
          final parsed = _parseTaskContent(content, lineNumber);
          if (parsed case Failure(:final error)) {
            return Failure(error);
          }
          current = (parsed as Success<_RawTask, PlanImportFailure>).value;
          rawTasks.add(current);
        } else if (current != null && content.isNotEmpty) {
          current.subItems.add(content);
        }
        continue;
      }
      final bullet = RegExp(r'^\s+-\s+(.+)$').firstMatch(line);
      if (bullet != null) {
        if (current != null) {
          current.subItems.add(bullet.group(1)!.trim());
        }
        continue;
      }
      if (line.trim().isEmpty) {
        continue;
      }
      if (rawTasks.isEmpty && !line.trimLeft().startsWith('#')) {
        introLines.add(line.trim());
      } else if (line.startsWith('## ') || line.startsWith('### ')) {
        current = null;
      }
    }

    if (rawTasks.isEmpty) {
      return const Failure(PlanImportFailure('没有找到任何 - [ ] 任务项'));
    }
    if (rawTasks.length > maxTasks) {
      return const Failure(PlanImportFailure('单个计划最多包含 200 条任务'));
    }

    final title = _firstNonEmpty([meta['title'], headingTitle, fallbackTitle]);
    if (title == null) {
      return const Failure(
        PlanImportFailure('缺少计划标题（frontmatter title 或 # 标题）'),
      );
    }
    if (title.length > maxTitleLength) {
      return const Failure(PlanImportFailure('计划标题不能超过 120 字'));
    }

    final tasksResult = _finalizeTasks(
      rawTasks,
      defaultMinutes: defaultMinutes,
    );
    if (tasksResult case Failure(:final error)) {
      return Failure(error);
    }
    final tasks =
        (tasksResult as Success<List<PlanTaskDraft>, PlanImportFailure>).value;

    final anchor =
        (anchorDate as Success<LocalDate?, PlanImportFailure>).value ??
        _earliestRawDate(rawTasks);

    final warnings = <String>[
      if (skippedCompleted > 0) '已跳过 $skippedCompleted 条已完成任务',
    ];

    return Success(
      PlanImportDraft(
        title: title,
        description:
            _firstNonEmpty([meta['description'], introLines.join('\n')]) ?? '',
        anchorDate: anchor,
        weeklyTargetMinutes:
            (weeklyMinutes as Success<int?, PlanImportFailure>).value,
        defaultReminderTime:
            (defaultReminder as Success<LocalTime?, PlanImportFailure>).value,
        tasks: tasks,
        warnings: warnings,
      ),
    );
  }

  static Result<PlanImportDraft, PlanImportFailure> parseCsvText(
    String rawText, {
    String? fallbackTitle,
    bool requireScheduleColumn = false,
  }) {
    if (rawText.length > maxFileBytes) {
      return const Failure(PlanImportFailure('文件不能超过 256 KB'));
    }
    final rows = _readCsv(_normalizeText(rawText));
    if (rows case Failure(:final error)) {
      return Failure(error);
    }
    final records = (rows as Success<List<_CsvRow>, PlanImportFailure>).value;
    if (records.isEmpty) {
      return const Failure(PlanImportFailure('CSV 为空'));
    }
    final header = records.first;
    final columns = <String, int>{};
    for (var i = 0; i < header.cells.length; i++) {
      final key = _canonicalHeader(header.cells[i]);
      if (key != null && !columns.containsKey(key)) {
        columns[key] = i;
      }
    }
    final actionColumn = columns['action'];
    final topicColumn = columns['topic'];
    final titleColumn = actionColumn ?? topicColumn;
    final dayColumn = columns['day'];
    final dateColumn = columns['date'];
    if (titleColumn == null) {
      return const Failure(PlanImportFailure('CSV 缺少标题列（title / 主题 / 核心任务）'));
    }
    if (requireScheduleColumn && dayColumn == null && dateColumn == null) {
      return const Failure(PlanImportFailure('CSV 缺少 day / date 排期列'));
    }

    final rawTasks = <_RawTask>[];
    for (var r = 1; r < records.length; r++) {
      final record = records[r];
      if (record.cells.every((cell) => cell.trim().isEmpty)) {
        continue;
      }
      if (record.cells.length > header.cells.length) {
        return Failure(
          PlanImportFailure(
            '列数多于表头（${record.cells.length} > ${header.cells.length}）',
            line: record.line,
          ),
        );
      }
      String cellAt(int? column) =>
          column != null && column < record.cells.length
          ? record.cells[column].trim()
          : '';
      final topic = cellAt(topicColumn);
      final action = cellAt(actionColumn);
      final resolvedTitle = actionColumn != null && topicColumn != null
          ? (action.isEmpty || action == topic
                ? (action.isEmpty ? topic : action)
                : '$topic：$action')
          : cellAt(titleColumn);
      final raw = _RawTask(
        title: resolvedTitle,
        deliverable: cellAt(columns['deliverable']),
        line: record.line,
      );
      final dayText = cellAt(dayColumn);
      if (dayText.isNotEmpty) {
        final day = int.tryParse(dayText);
        if (day == null || day < 1) {
          return Failure(
            PlanImportFailure('day 必须是大于等于 1 的整数', line: record.line),
          );
        }
        raw.dayOffset = day - 1;
      } else if (dateColumn != null && cellAt(dateColumn).isNotEmpty) {
        final parsed = LocalDate.parse(cellAt(dateColumn));
        if (parsed case Failure(:final error)) {
          return Failure(PlanImportFailure(error, line: record.line));
        }
        raw.explicitDate = (parsed as Success<LocalDate, String>).value;
      }
      final minutesText = cellAt(columns['minutes']);
      if (minutesText.isNotEmpty) {
        final minutes = _parseMinutesValue(minutesText);
        if (minutes == null) {
          return Failure(
            PlanImportFailure('时长必须是 1～1440 的分钟数', line: record.line),
          );
        }
        raw.minutes = minutes;
      }
      final reminderText = cellAt(columns['reminderTime']);
      if (reminderText.isNotEmpty) {
        final parsed = LocalTime.parse(reminderText);
        if (parsed case Failure(:final error)) {
          return Failure(PlanImportFailure(error, line: record.line));
        }
        raw.reminderTime = (parsed as Success<LocalTime, String>).value;
      }
      final priorityText = cellAt(columns['priority']);
      if (priorityText.isNotEmpty) {
        final parsed = _parsePriority(priorityText);
        if (parsed == null) {
          return Failure(
            PlanImportFailure('未知优先级：$priorityText', line: record.line),
          );
        }
        raw.priority = parsed;
      }
      rawTasks.add(raw);
    }

    if (rawTasks.isEmpty) {
      return const Failure(PlanImportFailure('CSV 没有可导入的任务行'));
    }
    if (rawTasks.length > maxTasks) {
      return const Failure(PlanImportFailure('单个计划最多包含 200 条任务'));
    }
    final tasksResult = _finalizeTasks(
      rawTasks,
      defaultMinutes: defaultMinutes,
    );
    if (tasksResult case Failure(:final error)) {
      return Failure(error);
    }
    final tasks =
        (tasksResult as Success<List<PlanTaskDraft>, PlanImportFailure>).value;
    final anchor = _earliestRawDate(rawTasks);
    return Success(
      PlanImportDraft(
        title: _firstNonEmpty([fallbackTitle]) ?? '导入的计划',
        description: '',
        anchorDate: anchor,
        weeklyTargetMinutes: null,
        defaultReminderTime: null,
        tasks: tasks,
        warnings: const [],
      ),
    );
  }

  static Result<PlanImportDraft, PlanImportFailure> _parseZip(
    Uint8List bytes, {
    required String fallbackTitle,
  }) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      return const Failure(PlanImportFailure('不是有效的 zip 压缩包'));
    }
    final entries = <String, _ZipEntry>{};
    var totalSize = 0;
    for (final file in archive.files) {
      final name = file.name.replaceAll('\\', '/');
      if (!file.isFile) {
        continue;
      }
      if (_isIgnoredZipEntry(name)) {
        continue;
      }
      if (name.startsWith('/') ||
          name.startsWith('~') ||
          name.contains(':') ||
          name.split('/').contains('..')) {
        return Failure(PlanImportFailure('压缩包包含不安全路径：$name'));
      }
      if ((file.mode & 0xF000) == 0xA000) {
        return Failure(PlanImportFailure('压缩包不允许包含符号链接：$name'));
      }
      if (_extensionOf(name) == 'zip') {
        return Failure(PlanImportFailure('压缩包不允许嵌套 zip：$name'));
      }
      if (entries.length >= maxZipEntries) {
        return const Failure(PlanImportFailure('压缩包内文件不能超过 50 个'));
      }
      if (file.size > maxFileBytes) {
        return Failure(PlanImportFailure('压缩包内单个文件不能超过 256 KB：$name'));
      }
      totalSize += file.size;
      if (totalSize > maxZipBytes) {
        return const Failure(PlanImportFailure('压缩包解压后总大小不能超过 2 MB'));
      }
      entries[name] = _ZipEntry(name: name, file: file);
    }

    final textEntries = <String, String>{};
    var ignoredBinaryCount = 0;
    for (final entry in entries.values) {
      final ext = _extensionOf(entry.name);
      if (ext != 'md' && ext != 'markdown' && ext != 'csv' && ext != 'txt') {
        ignoredBinaryCount += 1;
        continue;
      }
      final raw = entry.file.readBytes() ?? const <int>[];
      final decoded = _decodeUtf8(Uint8List.fromList(raw));
      if (decoded case Failure(:final error)) {
        return Failure(PlanImportFailure('${entry.name}：${error.message}'));
      }
      textEntries[entry.name] = _normalizeText(
        (decoded as Success<String, PlanImportFailure>).value,
      );
    }

    final selected = _selectZipEntry(textEntries);
    if (selected case Failure(:final error)) {
      return Failure(error);
    }
    final entryName = (selected as Success<String, PlanImportFailure>).value;
    final content = textEntries[entryName]!;
    final ext = _extensionOf(entryName);
    final fallback =
        entryName.toLowerCase() == 'plan.csv' ||
            entryName.toLowerCase() == 'plan.md'
        ? fallbackTitle
        : _baseName(entryName);
    final parsed = ext == 'csv'
        ? parseCsvText(
            content,
            fallbackTitle: fallbackTitle.isNotEmpty ? fallbackTitle : fallback,
          )
        : parseMarkdownText(content, fallbackTitle: fallback);
    if (parsed case Failure(:final error)) {
      return Failure(
        PlanImportFailure('$entryName：${error.message}', line: error.line),
      );
    }
    final draft = (parsed as Success<PlanImportDraft, PlanImportFailure>).value;

    final attachmentNames =
        textEntries.keys.where((name) => name != entryName).toList()..sort();
    final buffer = StringBuffer();
    for (final name in attachmentNames) {
      buffer.write('\n\n## 附件：$name\n\n${textEntries[name]!.trim()}');
    }
    return Success(
      draft.withAttachments(buffer.toString(), [
        if (ignoredBinaryCount > 0) '已忽略 $ignoredBinaryCount 个非文本文件',
      ]),
    );
  }

  static Result<String, PlanImportFailure> _selectZipEntry(
    Map<String, String> textEntries,
  ) {
    final rootPlanMd = textEntries.keys
        .where((name) => !name.contains('/') && name.toLowerCase() == 'plan.md')
        .toList();
    if (rootPlanMd.length == 1) {
      return Success(rootPlanMd.first);
    }
    final rootPlanCsv = textEntries.keys
        .where(
          (name) => !name.contains('/') && name.toLowerCase() == 'plan.csv',
        )
        .toList();
    if (rootPlanCsv.length == 1) {
      return Success(rootPlanCsv.first);
    }

    final markdownCandidates = textEntries.entries
        .where(
          (entry) =>
              _extensionOf(entry.key) != 'csv' &&
              _extensionOf(entry.key) != 'txt' &&
              RegExp(r'^- \[ \]\s+\S', multiLine: true).hasMatch(entry.value),
        )
        .map((entry) => entry.key)
        .toList();
    if (markdownCandidates.length == 1) {
      return Success(markdownCandidates.first);
    }
    if (markdownCandidates.length > 1) {
      return Failure(
        PlanImportFailure(
          '压缩包内有多个含任务的 Markdown（${markdownCandidates.join('、')}），请将主计划命名为 plan.md',
        ),
      );
    }

    final csvCandidates = <String>[];
    for (final entry in textEntries.entries) {
      if (_extensionOf(entry.key) != 'csv') {
        continue;
      }
      final parsed = parseCsvText(entry.value, requireScheduleColumn: true);
      if (parsed is Success<PlanImportDraft, PlanImportFailure>) {
        csvCandidates.add(entry.key);
      }
    }
    if (csvCandidates.length == 1) {
      return Success(csvCandidates.first);
    }
    if (csvCandidates.length > 1) {
      return Failure(
        PlanImportFailure(
          '压缩包内有多个候选 CSV（${csvCandidates.join('、')}），请将主计划命名为 plan.csv',
        ),
      );
    }
    return const Failure(
      PlanImportFailure('压缩包内找不到主计划，请添加 plan.md 或 plan.csv'),
    );
  }

  static Result<List<PlanTaskDraft>, PlanImportFailure> _finalizeTasks(
    List<_RawTask> rawTasks, {
    required int defaultMinutes,
  }) {
    final hasExplicitDates = rawTasks.any((task) => task.explicitDate != null);
    final anchor = hasExplicitDates ? _earliestRawDate(rawTasks) : null;
    final tasks = <PlanTaskDraft>[];
    for (var i = 0; i < rawTasks.length; i++) {
      final raw = rawTasks[i];
      final title = raw.title.trim();
      if (title.isEmpty) {
        return Failure(PlanImportFailure('任务标题不能为空', line: raw.line));
      }
      if (title.length > maxTitleLength) {
        return Failure(PlanImportFailure('任务标题不能超过 120 字', line: raw.line));
      }
      final details = <String>[
        if (raw.deliverable.trim().isNotEmpty) raw.deliverable.trim(),
        ...raw.subItems.where((item) => item.isNotEmpty),
      ];
      final deliverable = details.join('；');
      final suffix = deliverable.isEmpty ? '' : '（产出：$deliverable）';
      final maxSuffix = maxTitleLength - title.length;
      if (maxSuffix <= 0 && suffix.isNotEmpty) {
        return Failure(PlanImportFailure('任务标题过长，无法附加产出说明', line: raw.line));
      }
      final fullTitle = suffix.isEmpty
          ? title
          : title + _truncate(suffix, maxSuffix);

      var offset = raw.dayOffset ?? i;
      final explicit = raw.explicitDate;
      if (explicit != null && anchor != null) {
        final diff = _daysBetween(anchor, explicit);
        if (diff < 0) {
          return Failure(PlanImportFailure('日期早于计划开始日期', line: raw.line));
        }
        offset = diff;
      }
      tasks.add(
        PlanTaskDraft(
          title: fullTitle,
          dayOffset: offset,
          estimatedMinutes: raw.minutes ?? defaultMinutes,
          priority: raw.priority ?? TaskPriority.normal,
          reminderTime: raw.reminderTime,
          deliverable: deliverable,
          sourceLine: raw.line,
        ),
      );
    }
    return Success(tasks);
  }

  static LocalDate? _earliestRawDate(List<_RawTask> tasks) {
    LocalDate? earliest;
    for (final task in tasks) {
      final date = task.explicitDate;
      if (date != null && (earliest == null || date.compareTo(earliest) < 0)) {
        earliest = date;
      }
    }
    return earliest;
  }

  static Result<_RawTask, PlanImportFailure> _parseTaskContent(
    String content,
    int line,
  ) {
    if (content.isEmpty) {
      return Failure(PlanImportFailure('任务标题不能为空', line: line));
    }
    final segments = content
        .split(RegExp(r'[｜|]'))
        .map((s) => s.trim())
        .toList();
    if (segments.first.isEmpty) {
      return Failure(PlanImportFailure('任务标题不能为空', line: line));
    }
    final raw = _RawTask(title: segments.first, line: line);

    final prefix = RegExp(
      r'^(?:[Dd]ay\s*(\d+)|第\s*(\d+)\s*天|(\d{4}-\d{2}-\d{2}))(?:\s*[·、.:：-]\s*|\s+)',
    ).firstMatch(raw.title);
    if (prefix != null) {
      final dayText = prefix.group(1) ?? prefix.group(2);
      if (dayText != null) {
        final day = int.parse(dayText);
        if (day < 1) {
          return Failure(PlanImportFailure('Day 序号必须大于等于 1', line: line));
        }
        raw.dayOffset = day - 1;
      } else {
        final parsed = LocalDate.parse(prefix.group(3)!);
        if (parsed case Failure(:final error)) {
          return Failure(PlanImportFailure(error, line: line));
        }
        raw.explicitDate = (parsed as Success<LocalDate, String>).value;
      }
    }

    for (var i = 1; i < segments.length; i++) {
      final segment = segments[i];
      if (segment.isEmpty) {
        continue;
      }
      final kv = _splitKeyValue(segment);
      if (kv == null) {
        final minutes = _parseMinutesValue(segment);
        if (minutes != null) {
          raw.minutes = minutes;
        } else if (RegExp(r'^\d{2}:\d{2}$').hasMatch(segment)) {
          final parsed = LocalTime.parse(segment);
          if (parsed case Failure(:final error)) {
            return Failure(PlanImportFailure(error, line: line));
          }
          raw.reminderTime = (parsed as Success<LocalTime, String>).value;
        } else {
          raw.subItems.add(segment);
        }
        continue;
      }
      final key = kv.$1.trim().toLowerCase();
      final value = kv.$2.trim();
      switch (key) {
        case 'day' || '天数':
          final day = int.tryParse(value);
          if (day == null || day < 1) {
            return Failure(PlanImportFailure('Day 必须是大于等于 1 的整数', line: line));
          }
          raw.dayOffset = day - 1;
        case '日期' || 'date':
          final parsed = LocalDate.parse(value);
          if (parsed case Failure(:final error)) {
            return Failure(PlanImportFailure(error, line: line));
          }
          raw.explicitDate = (parsed as Success<LocalDate, String>).value;
        case '时长' || 'minutes':
          final minutes = _parseMinutesValue(value);
          if (minutes == null) {
            return Failure(PlanImportFailure('时长必须是 1～1440 的分钟数', line: line));
          }
          raw.minutes = minutes;
        case '提醒' || 'reminder' || 'remindertime':
          final parsed = LocalTime.parse(value);
          if (parsed case Failure(:final error)) {
            return Failure(PlanImportFailure(error, line: line));
          }
          raw.reminderTime = (parsed as Success<LocalTime, String>).value;
        case '优先级' || 'priority':
          final priority = _parsePriority(value);
          if (priority == null) {
            return Failure(PlanImportFailure('未知优先级：$value', line: line));
          }
          raw.priority = priority;
        case '产出' || 'deliverable':
          raw.deliverable = value;
        default:
          return Failure(PlanImportFailure('未知的任务属性：${kv.$1}', line: line));
      }
    }
    return Success(raw);
  }

  static Result<List<_CsvRow>, PlanImportFailure> _readCsv(String text) {
    final rows = <_CsvRow>[];
    final cells = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var line = 1;
    var rowStartLine = 1;
    var i = 0;

    void endField() {
      cells.add(field.toString());
      field.clear();
    }

    void endRow() {
      endField();
      rows.add(_CsvRow(List.unmodifiable(cells), rowStartLine));
      cells.clear();
      rowStartLine = line + 1;
    }

    while (i < text.length) {
      final char = text[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i += 1;
          continue;
        }
        if (char == '\n') {
          line += 1;
        }
        field.write(char);
        i += 1;
        continue;
      }
      if (char == '"' && field.isEmpty) {
        inQuotes = true;
        i += 1;
        continue;
      }
      if (char == ',') {
        endField();
        i += 1;
        continue;
      }
      if (char == '\n') {
        endRow();
        line += 1;
        i += 1;
        rowStartLine = line;
        continue;
      }
      field.write(char);
      i += 1;
    }
    if (inQuotes) {
      return Failure(PlanImportFailure('CSV 引号未闭合', line: rowStartLine));
    }
    if (field.isNotEmpty || cells.isNotEmpty) {
      endRow();
    }
    return Success(rows);
  }

  static String? _canonicalHeader(String raw) {
    final key = raw.trim().toLowerCase();
    return switch (key) {
      'day' || '天数' || '第几天' => 'day',
      'date' || 'planneddate' || 'planned_date' || '日期' || '计划日期' => 'date',
      'title' || '任务' || '任务标题' => 'action',
      '核心任务' => 'action',
      '主题' || 'topic' => 'topic',
      'deliverable' || '成果' || '产出' || '交付物' => 'deliverable',
      'minutes' ||
      'estimatedminutes' ||
      'estimated_minutes' ||
      '时长' ||
      '预计分钟' => 'minutes',
      'remindertime' || 'reminder_time' || '提醒时间' || '提醒' => 'reminderTime',
      'priority' || '优先级' => 'priority',
      _ => null,
    };
  }

  static Result<String, PlanImportFailure> _decodeUtf8(Uint8List bytes) {
    var start = 0;
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      start = 3;
    }
    try {
      return Success(utf8.decode(bytes.sublist(start), allowMalformed: false));
    } on FormatException {
      return const Failure(PlanImportFailure('文件不是有效的 UTF-8 编码'));
    }
  }

  static String _normalizeText(String text) {
    final withoutBom = text.startsWith('\uFEFF') ? text.substring(1) : text;
    return withoutBom.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  static (String, String)? _splitKeyValue(String text) {
    final full = text.indexOf('：');
    final half = text.indexOf(':');
    final int split;
    if (full < 0) {
      split = half;
    } else if (half < 0) {
      split = full;
    } else {
      split = full < half ? full : half;
    }
    if (split <= 0) {
      return null;
    }
    return (text.substring(0, split).trim(), text.substring(split + 1).trim());
  }

  static String _unquote(String value) {
    final trimmed = value.trim();
    if (trimmed.length >= 2 &&
        ((trimmed.startsWith('"') && trimmed.endsWith('"')) ||
            (trimmed.startsWith("'") && trimmed.endsWith("'")))) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }

  static Result<LocalDate?, PlanImportFailure> _parseOptionalDate(
    String? value,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return const Success(null);
    }
    return LocalDate.parse(value.trim()).when(
      success: (date) => Success(date),
      failure: (error) => Failure(PlanImportFailure('$label：$error')),
    );
  }

  static Result<LocalTime?, PlanImportFailure> _parseOptionalTime(
    String? value,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return const Success(null);
    }
    return LocalTime.parse(value.trim()).when(
      success: (time) => Success(time),
      failure: (error) => Failure(PlanImportFailure('$label：$error')),
    );
  }

  static Result<int?, PlanImportFailure> _parseOptionalMinutes(
    String? value,
    String label, {
    bool allowZero = false,
  }) {
    if (value == null || value.trim().isEmpty) {
      return const Success(null);
    }
    final parsed = _parseMinutesValue(value, allowZero: allowZero);
    if (parsed == null) {
      return Failure(PlanImportFailure('$label 必须是有效分钟数'));
    }
    return Success(parsed);
  }

  static int? _parseMinutesValue(String value, {bool allowZero = false}) {
    final match = RegExp(
      r'^(\d+)\s*(?:m|min|分钟)?$',
      caseSensitive: false,
    ).firstMatch(value.trim());
    if (match == null) {
      return null;
    }
    final minutes = int.parse(match.group(1)!);
    final min = allowZero ? 0 : 1;
    return minutes >= min && minutes <= 1440 ? minutes : null;
  }

  static TaskPriority? _parsePriority(String value) {
    return switch (value.trim().toLowerCase()) {
      'high' || '高' || '高优先级' => TaskPriority.high,
      'low' || '低' || '低优先级' => TaskPriority.low,
      'normal' || '中' || '普通' || '默认' => TaskPriority.normal,
      _ => null,
    };
  }

  static int _daysBetween(LocalDate from, LocalDate to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  static String _truncate(String text, int maxLength) {
    if (maxLength <= 0) {
      return '';
    }
    if (text.length <= maxLength) {
      return text;
    }
    if (maxLength == 1) {
      return '…';
    }
    return '${text.substring(0, maxLength - 1)}…';
  }

  static String? _firstNonEmpty(Iterable<String?> values) {
    for (final value in values) {
      final trimmed = value?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return null;
  }

  static String _extensionOf(String name) {
    final base = name.replaceAll('\\', '/').split('/').last;
    final dot = base.lastIndexOf('.');
    return dot < 0 ? '' : base.substring(dot + 1).toLowerCase();
  }

  static String _baseName(String name) {
    final base = name.replaceAll('\\', '/').split('/').last;
    final dot = base.lastIndexOf('.');
    return dot <= 0 ? base : base.substring(0, dot);
  }

  static bool _isIgnoredZipEntry(String name) {
    return name.startsWith('__MACOSX/') ||
        name
            .split('/')
            .any((part) => part == '.DS_Store' || part.startsWith('._'));
  }
}

final class _RawTask {
  _RawTask({required this.title, required this.line, this.deliverable = ''});

  final String title;
  final int line;
  String deliverable;
  final List<String> subItems = [];
  int? dayOffset;
  LocalDate? explicitDate;
  int? minutes;
  LocalTime? reminderTime;
  TaskPriority? priority;
}

final class _CsvRow {
  const _CsvRow(this.cells, this.line);

  final List<String> cells;
  final int line;
}

final class _ZipEntry {
  const _ZipEntry({required this.name, required this.file});

  final String name;
  final ArchiveFile file;
}
