import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/data/repositories/local_settings.dart';

/// Light, dark, or follow the system. Document 05 requires all three.
final themeModeProvider = Provider<ThemeMode>(
  (ref) => themeModeOf(ref.watch(localSettingsProvider).theme),
);

ThemeMode themeModeOf(ThemePreference preference) {
  return switch (preference) {
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
    ThemePreference.system => ThemeMode.system,
  };
}

ThemePreference themePreferenceOf(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.light => ThemePreference.light,
    ThemeMode.dark => ThemePreference.dark,
    ThemeMode.system => ThemePreference.system,
  };
}
