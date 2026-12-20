import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/widgets/adaptive_form_sheet.dart';
import 'package:studyflow/application/use_cases/study_failure.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

Future<void> showTaskForm(
  BuildContext context,
  WidgetRef ref, {
  StudyTask? existing,
  String? goalId,
}) {
  return showAdaptiveForm<void>(
    context: context,
    title: existing == null ? '添加任务' : '编辑任务',
    builder: (context) => TaskForm(existing: existing, goalId: goalId),
  );
}

class TaskForm extends ConsumerStatefulWidget {
  const TaskForm({this.existing, this.goalId, super.key});

  final StudyTask? existing;
  final String? goalId;

  @override
  ConsumerState<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<TaskForm> {
  late final TextEditingController _title;
  late final TextEditingController _minutes;
  late final TextEditingController _reminder;
  var _unlimited = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.existing?.title ?? '');
    _unlimited =
        widget.existing != null && widget.existing!.estimatedMinutes == null;
    _minutes = TextEditingController(
      text: _unlimited ? '' : '${widget.existing?.estimatedMinutes ?? 25}',
    );
    _reminder = TextEditingController(text: _existingReminder());
  }

  String _existingReminder() {
    final ruleId = widget.existing?.reminderRuleId;
    if (ruleId == null) {
      return '';
    }
    final snapshot = ref.read(studySnapshotProvider).asData?.value;
    final rule = snapshot?.reminderRules
        .where((item) => item.id == ruleId && !item.isDeleted)
        .firstOrNull;
    return rule?.timeOfDay.toJson() ?? '';
  }

  @override
  void dispose() {
    _title.dispose();
    _minutes.dispose();
    _reminder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('task-title'),
          controller: _title,
          decoration: const InputDecoration(labelText: '标题'),
        ),
        TextField(
          key: const Key('task-minutes'),
          controller: _minutes,
          enabled: !_unlimited,
          decoration: const InputDecoration(labelText: '预计分钟'),
          keyboardType: TextInputType.number,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _unlimited,
          onChanged: (value) => setState(() => _unlimited = value ?? false),
          title: const Text('不限时长'),
        ),
        TextField(
          key: const Key('task-reminder'),
          controller: _reminder,
          decoration: const InputDecoration(
            labelText: '提醒时间',
            hintText: '08:30',
            helperText: '应用运行时会弹出提醒；系统通知尚未接入，关闭应用后不会响铃。',
          ),
        ),
        FormSubmitFooter(
          error: _error,
          label: '保存',
          buttonKey: const Key('save-task'),
          onSubmit: _save,
        ),
      ],
    );
  }

  Future<void> _save() async {
    final actions = ref.read(studyActionsProvider);
    final parsed = int.tryParse(_minutes.text.trim());
    final int? minutes = _unlimited ? null : parsed ?? -1;
    final reminderText = _reminder.text.trim();
    LocalTime? reminder;
    if (reminderText.isNotEmpty) {
      final parsedTime = LocalTime.parse(reminderText);
      if (parsedTime case Failure(:final error)) {
        setState(() => _error = error);
        return;
      }
      reminder = (parsedTime as Success<LocalTime, String>).value;
    }
    final Result<StudyTask, StudyFailure> result;
    if (widget.existing == null) {
      result = await actions.createTask(
        title: _title.text,
        goalId: widget.goalId,
        estimatedMinutes: minutes,
      );
    } else {
      result = await actions.updateTask(
        id: widget.existing!.id,
        title: _title.text,
        estimatedMinutes: _unlimited ? null : parsed,
        clearEstimatedMinutes: _unlimited,
      );
    }
    if (!mounted) {
      return;
    }
    if (result case Failure(:final error)) {
      setState(() => _error = error.message);
      return;
    }
    final task = (result as Success<StudyTask, StudyFailure>).value;
    final Result<StudyTask, StudyFailure> reminderResult;
    if (reminder == null) {
      reminderResult = widget.existing == null
          ? Success(task)
          : await actions.clearTaskReminder(task.id);
    } else {
      reminderResult = await actions.setTaskReminder(
        taskId: task.id,
        timeOfDay: reminder,
        repeat: ReminderRepeat.daily,
      );
    }
    if (!mounted) {
      return;
    }
    if (reminderResult case Failure(:final error)) {
      setState(() => _error = error.message);
      return;
    }
    Navigator.of(context).pop();
  }
}
