import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(StudyFlowTokens.space16),
      child: FeaturePlaceholder(
        icon: Icons.insights_outlined,
        title: '统计功能还在开发中',
        reason: '完成学习任务并记录时长后，这里会汇总你的每日与每周投入。',
      ),
    );
  }
}
