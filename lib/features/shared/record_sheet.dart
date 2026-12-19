import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/widgets/adaptive_form_sheet.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

Future<void> showRecordSheet(
  BuildContext context,
  WidgetRef ref,
  StudyTask task,
) {
  return showAdaptiveForm<void>(
    context: context,
    title: '记录学习',
    builder: (context) => _RecordForm(task: task),
  );
}

class _RecordForm extends ConsumerStatefulWidget {
  const _RecordForm({required this.task});

  final StudyTask task;

  @override
  ConsumerState<_RecordForm> createState() => _RecordFormState();
}

class _RecordFormState extends ConsumerState<_RecordForm> {
  final _minutes = TextEditingController(text: '25');
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _minutes.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.task.title),
        TextField(
          key: const Key('record-minutes'),
          controller: _minutes,
          decoration: const InputDecoration(labelText: '实际分钟'),
          keyboardType: TextInputType.number,
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(labelText: '备注'),
        ),
        FormSubmitFooter(
          error: _error,
          label: '保存记录',
          buttonKey: const Key('save-record'),
          onSubmit: _save,
        ),
      ],
    );
  }

  Future<void> _save() async {
    final minutes = int.tryParse(_minutes.text.trim());
    final result = await ref
        .read(studyActionsProvider)
        .recordDuration(
          taskId: widget.task.id,
          minutes: minutes ?? -1,
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        );
    if (!mounted) {
      return;
    }
    if (result case Failure(:final error)) {
      setState(() => _error = error.message);
      return;
    }
    Navigator.of(context).pop();
  }
}
