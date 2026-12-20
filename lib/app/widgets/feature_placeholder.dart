import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';

/// Explains an empty area and offers an optional next action.
class FeaturePlaceholder extends StatelessWidget {
  const FeaturePlaceholder({
    required this.title,
    required this.reason,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.actionKey,
    super.key,
  });

  final String title;
  final String reason;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(StudyFlowTokens.space20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.brandSoft,
                  borderRadius: BorderRadius.circular(
                    StudyFlowTokens.radiusControl,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(StudyFlowTokens.space8),
                  child: Icon(icon, size: 22, color: colors.brand),
                ),
              ),
              const SizedBox(height: StudyFlowTokens.space12),
            ],
            Text(title, style: textTheme.titleMedium),
            const SizedBox(height: StudyFlowTokens.space8),
            Text(
              reason,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: StudyFlowTokens.space16),
              OutlinedButton(
                key: actionKey,
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.brand,
                  side: BorderSide(color: colors.brand),
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
