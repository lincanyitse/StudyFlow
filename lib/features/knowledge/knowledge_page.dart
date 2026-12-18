import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class KnowledgePage extends StatelessWidget {
  const KnowledgePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: '知识库还是空的',
      reason: '首期卡片只保存纯文本的问题和答案，避免媒体同步挡住学习闭环。',
      nextStep: '下一步：新建一张知识卡片，问题和答案都需要填写。',
    );
  }
}
