import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: '还没有学习计划',
      reason: '长期目标会列在这里。名称就够了，描述和周期可以以后再补。',
      nextStep: '下一步：新建一个学习目标，再把它拆成今天能完成的任务。',
    );
  }
}
