import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';

/// Phone sheets stay above the keyboard. Wider windows use a dialog.
Future<T?> showAdaptiveForm<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
}) {
  final mobile = MediaQuery.sizeOf(context).width < StudyFlowTokens.tablet;
  if (!mobile) {
    return showDialog<T>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(width: 440, child: builder(context)),
        );
      },
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final colors = context.studyColors;
      final inset = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: Material(
          color: colors.surface,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(StudyFlowTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: StudyFlowTokens.space16),
                  builder(context),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class FormErrorText extends StatelessWidget {
  const FormErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.error_outline, color: context.studyColors.danger, size: 18),
        const SizedBox(width: StudyFlowTokens.space8),
        Expanded(child: Text(message)),
      ],
    );
  }
}

/// Error text plus the primary submit button shared by adaptive forms.
class FormSubmitFooter extends StatelessWidget {
  const FormSubmitFooter({
    required this.error,
    required this.label,
    required this.buttonKey,
    required this.onSubmit,
    super.key,
  });

  final String? error;
  final String label;
  final Key buttonKey;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) FormErrorText(error!),
        const SizedBox(height: StudyFlowTokens.space12),
        FilledButton(key: buttonKey, onPressed: onSubmit, child: Text(label)),
      ],
    );
  }
}
