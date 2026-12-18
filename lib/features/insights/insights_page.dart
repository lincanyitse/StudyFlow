import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: '还没有学习记录',
      reason: '统计只根据本机的学习记录计算，不依赖云端分析。',
      nextStep: '下一步：完成一次学习任务后，这里会显示这段时间的投入。',
    );
  }
}
