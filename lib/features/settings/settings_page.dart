import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      title: '本机设置会放在这里',
      reason: '提醒、同步、备份和数据清理都会说明当前设备做得到什么。',
      nextStep: '下一步：右上角可以切换浅色、深色或跟随系统。提醒和备份接入后再出现在这里。',
    );
  }
}
