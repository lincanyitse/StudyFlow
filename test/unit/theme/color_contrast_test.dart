import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_theme.dart';

void main() {
  test('black on white is the WCAG maximum', () {
    expect(
      contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      closeTo(21, 0.05),
    );
  });

  test('light tokens keep the documented values', () {
    const colors = StudyFlowColors.light;
    expect(colors.bg, const Color(0xFFF6F7F5));
    expect(colors.surface, const Color(0xFFFFFFFF));
    expect(colors.surfaceMuted, const Color(0xFFEEF1ED));
    expect(colors.textPrimary, const Color(0xFF1F2A24));
    expect(colors.textSecondary, const Color(0xFF68746D));
    expect(colors.brand, const Color(0xFF467B68));
    expect(colors.brandSoft, const Color(0xFFE3EEE8));
    expect(colors.accent, const Color(0xFFD89A54));
    expect(colors.danger, const Color(0xFFB85E55));
    expect(colors.border, const Color(0xFFE3E8E3));
  });

  test('text pairs the shell actually uses meet WCAG AA', () {
    const light = StudyFlowColors.light;
    const dark = StudyFlowColors.dark;
    const white = Color(0xFFFFFFFF);

    final pairs = <(Color, Color)>[
      (light.textPrimary, light.bg),
      (light.textPrimary, light.surface),
      (light.textPrimary, light.surfaceMuted),
      (light.textPrimary, light.brandSoft),
      (light.textSecondary, light.bg),
      (light.textSecondary, light.surface),
      (white, light.brand),
      (light.brand, light.bg),
      (light.textPrimary, light.accent),
      (dark.textPrimary, dark.bg),
      (dark.textPrimary, dark.surface),
      (dark.textPrimary, dark.surfaceMuted),
      (dark.textPrimary, dark.brandSoft),
      (dark.textSecondary, dark.bg),
      (dark.textSecondary, dark.surface),
      (dark.bg, dark.brand),
      (dark.bg, dark.accent),
      (dark.bg, dark.danger),
      (dark.brand, dark.bg),
      (dark.accent, dark.bg),
      (dark.danger, dark.surface),
    ];

    for (final pair in pairs) {
      expect(
        contrastRatio(pair.$1, pair.$2),
        greaterThanOrEqualTo(4.5),
        reason: '${pair.$1} on ${pair.$2}',
      );
    }
  });

  test('danger icon on a surface meets the non-text contrast floor', () {
    expect(
      contrastRatio(
        StudyFlowColors.light.danger,
        StudyFlowColors.light.surface,
      ),
      greaterThanOrEqualTo(3),
    );
    expect(
      contrastRatio(StudyFlowColors.dark.danger, StudyFlowColors.dark.surface),
      greaterThanOrEqualTo(3),
    );
  });

  test('both themes expose the semantic colors', () {
    expect(
      StudyFlowTheme.light.extension<StudyFlowColors>(),
      StudyFlowColors.light,
    );
    expect(
      StudyFlowTheme.dark.extension<StudyFlowColors>(),
      StudyFlowColors.dark,
    );
  });
}

double contrastRatio(Color foreground, Color background) {
  final lighter = math.max(
    foreground.computeLuminance(),
    background.computeLuminance(),
  );
  final darker = math.min(
    foreground.computeLuminance(),
    background.computeLuminance(),
  );
  return (lighter + 0.05) / (darker + 0.05);
}
