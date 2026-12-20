import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';

/// Light and dark themes built from [StudyFlowColors].
abstract final class StudyFlowTheme {
  static final ThemeData light = _build(
    StudyFlowColors.light,
    Brightness.light,
  );
  static final ThemeData dark = _build(StudyFlowColors.dark, Brightness.dark);

  static ThemeData _build(StudyFlowColors colors, Brightness brightness) {
    // Light danger against white text is below WCAG AA. The shell does not
    // paint text on a danger fill; dark mode uses the page background, which
    // does pass.
    final onStrong = brightness == Brightness.light
        ? const Color(0xFFFFFFFF)
        : colors.bg;
    final onAccent = brightness == Brightness.light
        ? colors.textPrimary
        : colors.bg;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.brand,
      onPrimary: onStrong,
      primaryContainer: colors.brandSoft,
      onPrimaryContainer: colors.textPrimary,
      secondary: colors.accent,
      onSecondary: onAccent,
      error: colors.danger,
      onError: onStrong,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.border,
      surfaceTint: Colors.transparent,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(StudyFlowTokens.radiusControl),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.bg,
      extensions: [colors],
      textTheme: _textTheme(colors),
      dividerColor: colors.border,
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(StudyFlowTokens.radiusCard),
          side: BorderSide(color: colors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(StudyFlowTokens.radiusPanel),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, StudyFlowTokens.buttonHeight),
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, StudyFlowTokens.buttonHeight),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, StudyFlowTokens.buttonHeight),
          shape: shape,
          side: BorderSide(color: colors.border),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: colors.brandSoft,
          selectedForegroundColor: colors.textPrimary,
          foregroundColor: colors.textSecondary,
          side: BorderSide(color: colors.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 0.5,
        space: 1,
      ),
    );
  }

  static TextTheme _textTheme(StudyFlowColors colors) {
    const figures = [FontFeature.tabularFigures()];
    final body = TextStyle(color: colors.textPrimary, height: 1.5);
    return TextTheme(
      headlineMedium: body.copyWith(
        fontSize: 24,
        height: 1.35,
        fontWeight: FontWeight.w600,
        fontFeatures: figures,
      ),
      titleMedium: body.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        fontFeatures: figures,
      ),
      bodyLarge: body.copyWith(fontSize: 16, fontFeatures: figures),
      bodyMedium: body.copyWith(fontSize: 15, fontFeatures: figures),
      bodySmall: body.copyWith(
        fontSize: 13,
        color: colors.textSecondary,
        fontFeatures: figures,
      ),
      labelLarge: body.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        fontFeatures: figures,
      ),
    );
  }
}
