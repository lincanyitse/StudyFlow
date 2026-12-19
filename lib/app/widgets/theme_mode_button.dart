import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/theme_mode_controller.dart';

/// Switches among light, dark, and system appearance.
class ThemeModeButton extends ConsumerWidget {
  const ThemeModeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeModeProvider);
    return PopupMenuButton<ThemeMode>(
      tooltip: '外观',
      onSelected: (mode) {
        ref
            .read(localSettingsProvider.notifier)
            .setTheme(themePreferenceOf(mode));
      },
      itemBuilder: (context) {
        return [
          for (final (mode, label) in const [
            (ThemeMode.light, '浅色'),
            (ThemeMode.dark, '深色'),
            (ThemeMode.system, '跟随系统'),
          ])
            CheckedPopupMenuItem<ThemeMode>(
              value: mode,
              checked: mode == current,
              child: Text(label),
            ),
        ];
      },
      icon: const Icon(Icons.contrast),
    );
  }
}
