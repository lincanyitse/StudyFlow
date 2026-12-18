import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: '今天没有待复习的卡片',
      reason: '到期的知识卡片会进入这里。先看问题，再自己揭开答案。',
      nextStep: '下一步：在知识库记下第一张卡片后，复习队列才会出现。',
    );
  }
}
