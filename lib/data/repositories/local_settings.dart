/// Preferences that stay on this device. They are not part of the learning
/// snapshot, a backup, or sync.
enum ThemePreference {
  system,
  light,
  dark;

  static ThemePreference parse(String? text) {
    return switch (text) {
      'light' => ThemePreference.light,
      'dark' => ThemePreference.dark,
      _ => ThemePreference.system,
    };
  }
}

final class LocalSettings {
  const LocalSettings({
    required this.deviceId,
    this.theme = ThemePreference.system,
    this.remindersEnabled = true,
  });

  final String deviceId;
  final ThemePreference theme;
  final bool remindersEnabled;

  LocalSettings copyWith({ThemePreference? theme, bool? remindersEnabled}) {
    return LocalSettings(
      deviceId: deviceId,
      theme: theme ?? this.theme,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'deviceId': deviceId,
      'theme': theme.name,
      'remindersEnabled': remindersEnabled,
    };
  }
}
