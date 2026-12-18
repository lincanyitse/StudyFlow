import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';

/// Explains an empty area and names one next step.
class FeaturePlaceholder extends StatelessWidget {
  const FeaturePlaceholder({
    required this.title,
    required this.reason,
    required this.nextStep,
    super.key,
  });

  final String title;
  final String reason;
  final String nextStep;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: StudyFlowTokens.contentMaxWidth,
        ),
        child: ListView(
          padding: const EdgeInsets.all(StudyFlowTokens.space16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(StudyFlowTokens.space24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleMedium),
                    const SizedBox(height: StudyFlowTokens.space8),
                    Text(
                      reason,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: StudyFlowTokens.space16),
                    Text(nextStep, style: textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
