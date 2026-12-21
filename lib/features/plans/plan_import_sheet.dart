import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/router/app_router.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/adaptive_form_sheet.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/plans/plan_import.dart';

Future<void> showPlanImportSheet(BuildContext context, WidgetRef ref) {
  return showAdaptiveForm<void>(
    context: context,
    title: '导入学习计划',
    builder: (context) => const PlanImportForm(),
  );
}

class PlanImportForm extends ConsumerStatefulWidget {
  const PlanImportForm({super.key});

  @override
  ConsumerState<PlanImportForm> createState() => _PlanImportFormState();
}

class _PlanImportFormState extends ConsumerState<PlanImportForm> {
  final _paste = TextEditingController();
  final _uniformTime = TextEditingController(text: '20:00');
  PlanImportDraft? _draft;
  String? _sourceLabel;
  String? _error;
  LocalDate? _startDate;
  var _reminderMode = PlanReminderMode.fromFile;
  var _busy = false;

  @override
  void dispose() {
    _paste.dispose();
    _uniformTime.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final textTheme = Theme.of(context).textTheme;
    final colors = context.studyColors;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              key: const Key('pick-plan-file'),
              onPressed: _busy ? null : _pickFile,
              icon: const Icon(Icons.folder_open_outlined, size: 20),
              label: Text(_sourceLabel ?? '选择计划文件（.md / .csv / .zip）'),
            ),
            const SizedBox(height: StudyFlowTokens.space12),
            TextField(
              key: const Key('plan-paste-input'),
              controller: _paste,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '或粘贴 Markdown / CSV 文本',
                hintText: '---\ntitle: 14 天训练\n---\n- [ ] Day 1 · …',
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('parse-pasted-plan'),
                onPressed: _busy ? null : _parsePasted,
                child: const Text('解析文本'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: StudyFlowTokens.space8),
              KeyedSubtree(
                key: const Key('plan-import-error'),
                child: FormErrorText(_error!),
              ),
            ],
            if (draft != null) ...[
              const Divider(height: StudyFlowTokens.space24),
              Text(draft.title, style: textTheme.titleMedium),
              const SizedBox(height: StudyFlowTokens.space4),
              Text(
                '共 ${draft.tasks.length} 个任务 · 预计 ${draft.totalMinutes} 分钟',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              for (final warning in draft.warnings)
                Padding(
                  padding: const EdgeInsets.only(top: StudyFlowTokens.space4),
                  child: Text(
                    warning,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(height: StudyFlowTokens.space8),
              ListTile(
                key: const Key('plan-start-date'),
                contentPadding: EdgeInsets.zero,
                title: const Text('开始日期'),
                subtitle: Text(
                  _startDate?.toJson() ?? '',
                  style: textTheme.bodyMedium,
                ),
                trailing: const Icon(Icons.calendar_today_outlined, size: 20),
                onTap: _busy ? null : _pickStartDate,
              ),
              const SizedBox(height: StudyFlowTokens.space8),
              SegmentedButton<PlanReminderMode>(
                key: const Key('plan-reminder-mode'),
                segments: const [
                  ButtonSegment(
                    value: PlanReminderMode.fromFile,
                    label: Text('按文件'),
                  ),
                  ButtonSegment(
                    value: PlanReminderMode.uniform,
                    label: Text('统一时间'),
                  ),
                  ButtonSegment(
                    value: PlanReminderMode.none,
                    label: Text('不提醒'),
                  ),
                ],
                selected: {_reminderMode},
                onSelectionChanged: (selected) =>
                    setState(() => _reminderMode = selected.first),
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              if (_reminderMode == PlanReminderMode.uniform) ...[
                const SizedBox(height: StudyFlowTokens.space8),
                TextField(
                  key: const Key('plan-uniform-time'),
                  controller: _uniformTime,
                  decoration: const InputDecoration(
                    labelText: '统一提醒时间',
                    hintText: '20:00',
                  ),
                ),
              ],
              const SizedBox(height: StudyFlowTokens.space12),
              for (final task in draft.tasks) ...[
                _TaskPreviewRow(
                  title: task.title,
                  date: draft
                      .plannedDateFor(
                        task,
                        _startDate ?? ref.read(todayProvider),
                      )
                      .toJson(),
                  reminder: draft
                      .reminderTimeFor(
                        task,
                        mode: _reminderMode,
                        uniformTime: LocalTime.parse(_uniformTime.text.trim())
                            .asDataOrNull,
                      )
                      ?.toJson(),
                ),
                const Divider(height: 1),
              ],
            ],
            const SizedBox(height: StudyFlowTokens.space16),
            FormSubmitFooter(
              error: null,
              label: _busy ? '正在导入…' : '确认导入',
              buttonKey: const Key('confirm-import-plan'),
              onSubmit: draft == null || _busy ? () {} : _confirm,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFile() async {
    setState(() => _error = null);
    try {
      final picked = await ref.read(planFileGatewayProvider).pickPlan();
      if (picked == null || !mounted) {
        return;
      }
      final result = PlanImportParser.parse(
        fileName: picked.name,
        bytes: picked.bytes,
      );
      _applyResult(result, sourceLabel: picked.name);
    } on Object {
      if (mounted) {
        setState(() => _error = '读取文件失败，请重试');
      }
    }
  }

  void _parsePasted() {
    final text = _paste.text.trim();
    if (text.isEmpty) {
      setState(() {
        _draft = null;
        _error = '请先粘贴计划文本';
      });
      return;
    }
    final firstLine = text.split('\n').first.trim().toLowerCase();
    final looksCsv =
        !text.startsWith('---') &&
        (firstLine.startsWith('day,') ||
            firstLine.startsWith('date,') ||
            firstLine.contains(',主题,') ||
            firstLine.contains(',核心任务,'));
    final result = looksCsv
        ? PlanImportParser.parseCsvText(text, fallbackTitle: '粘贴的计划')
        : PlanImportParser.parseMarkdownText(text, fallbackTitle: '粘贴的计划');
    _applyResult(result, sourceLabel: '粘贴文本');
  }

  void _applyResult(
    Result<PlanImportDraft, PlanImportFailure> result, {
    required String sourceLabel,
  }) {
    if (!mounted) {
      return;
    }
    switch (result) {
      case Success(:final value):
        setState(() {
          _draft = value;
          _sourceLabel = sourceLabel;
          _startDate = value.resolveStartDate(ref.read(todayProvider));
          _error = null;
          if (value.defaultReminderTime != null) {
            _uniformTime.text = value.defaultReminderTime!.toJson();
          }
        });
      case Failure(:final error):
        setState(() {
          _draft = null;
          _error = error.displayMessage;
        });
    }
  }

  Future<void> _pickStartDate() async {
    final current = _startDate;
    final LocalDate initial = current ?? ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.utc(initial.year, initial.month, initial.day),
      firstDate: DateTime.utc(2020),
      lastDate: DateTime.utc(2100),
    );
    if (picked != null && mounted) {
      setState(
        () => _startDate = LocalDate(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _confirm() async {
    final draft = _draft;
    final startDate = _startDate;
    if (draft == null || startDate == null) {
      return;
    }
    LocalTime? uniformTime;
    if (_reminderMode == PlanReminderMode.uniform) {
      final parsed = LocalTime.parse(_uniformTime.text.trim());
      if (parsed case Failure(:final error)) {
        setState(() => _error = error);
        return;
      }
      uniformTime = (parsed as Success<LocalTime, String>).value;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    final result = await ref
        .read(planImporterProvider)
        .importPlan(
          draft: draft,
          startDate: startDate,
          reminderMode: _reminderMode,
          uniformReminderTime: uniformTime,
        );
    if (!mounted) {
      return;
    }
    switch (result) {
      case Success(:final value):
        navigator.pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '已导入 ${value.createdTasks} 个任务、${value.createdReminders} 条提醒',
            ),
          ),
        );
        if (router != null) {
          router.push(goalDetailPath(value.goalId));
        }
      case Failure(:final error):
        setState(() {
          _busy = false;
          _error = error.message;
        });
    }
  }
}

final class _TaskPreviewRow extends StatelessWidget {
  const _TaskPreviewRow({
    required this.title,
    required this.date,
    required this.reminder,
  });

  final String title;
  final String date;
  final String? reminder;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.studyColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: StudyFlowTokens.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.bodyMedium),
                Text(
                  date,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (reminder != null) ...[
            const SizedBox(width: StudyFlowTokens.space8),
            Icon(Icons.alarm, size: 14, color: colors.textSecondary),
            const SizedBox(width: 2),
            Text(reminder!, style: textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

extension on Result<LocalTime, String> {
  LocalTime? get asDataOrNull => switch (this) {
    Success(:final value) => value,
    Failure() => null,
  };
}
