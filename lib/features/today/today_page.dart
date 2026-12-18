import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: '今天还没有安排',
      reason: '学习目标、任务和复习队列会显示在这里。当前还没有本地学习数据。',
      nextStep: '下一步：创建第一个学习目标，并添加今天要完成的任务。',
    );
  }
}
