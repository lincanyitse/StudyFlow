import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/application/services/sync_status.dart';

/// Icon plus words for a [SyncStatus]. Color is not the only signal.
class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({required this.status, super.key});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final iconColor = status == SyncStatus.needsAttention
        ? colors.danger
        : colors.brand;
    return Tooltip(
      message: status.detail,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(StudyFlowTokens.radiusControl),
          border: Border.all(color: colors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StudyFlowTokens.space12,
            vertical: StudyFlowTokens.space8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconFor(status), size: 16, color: iconColor),
              const SizedBox(width: StudyFlowTokens.space8),
              Flexible(
                child: Text(
                  status.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(SyncStatus status) {
    return switch (status) {
      SyncStatus.localHealthy => Icons.smartphone_outlined,
      SyncStatus.offlineSaved => Icons.cloud_off_outlined,
      SyncStatus.discovering => Icons.travel_explore,
      SyncStatus.syncing => Icons.sync,
      SyncStatus.synced => Icons.cloud_done_outlined,
      SyncStatus.needsAttention => Icons.error_outline,
    };
  }
}
