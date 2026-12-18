import 'package:material_ui/material_ui.dart';

/// Semantic colors from docs/docs/05-ui-design-guidelines.md.
///
/// The light palette uses those tokens unchanged. Document 05 does not define
/// a dark palette, so [dark] is provisional: surfaces and text follow the HTML
/// prototype, and accent / danger are only used where they still meet WCAG AA
/// on the dark surfaces.
@immutable
class StudyFlowColors extends ThemeExtension<StudyFlowColors> {
  const StudyFlowColors({
    required this.bg,
    required this.surface,
    required this.surfaceMuted,
    required this.textPrimary,
    required this.textSecondary,
    required this.brand,
    required this.brandSoft,
    required this.accent,
    required this.danger,
    required this.border,
  });

  final Color bg;
  final Color surface;
  final Color surfaceMuted;
  final Color textPrimary;
  final Color textSecondary;
  final Color brand;
  final Color brandSoft;
  final Color accent;
  final Color danger;
  final Color border;

  static const light = StudyFlowColors(
    bg: Color(0xFFF6F7F5),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEEF1ED),
    textPrimary: Color(0xFF1F2A24),
    textSecondary: Color(0xFF68746D),
    brand: Color(0xFF467B68),
    brandSoft: Color(0xFFE3EEE8),
    accent: Color(0xFFD89A54),
    danger: Color(0xFFB85E55),
    border: Color(0xFFE3E8E3),
  );

  static const dark = StudyFlowColors(
    bg: Color(0xFF171E1A),
    surface: Color(0xFF202A24),
    surfaceMuted: Color(0xFF2A382F),
    textPrimary: Color(0xFFE8EEE9),
    textSecondary: Color(0xFFA0ACA3),
    brand: Color(0xFF83B49A),
    brandSoft: Color(0xFF293E32),
    accent: Color(0xFFE2B07A),
    danger: Color(0xFFE7A29C),
    border: Color(0xFF354139),
  );

  @override
  StudyFlowColors copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceMuted,
    Color? textPrimary,
    Color? textSecondary,
    Color? brand,
    Color? brandSoft,
    Color? accent,
    Color? danger,
    Color? border,
  }) {
    return StudyFlowColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      brand: brand ?? this.brand,
      brandSoft: brandSoft ?? this.brandSoft,
      accent: accent ?? this.accent,
      danger: danger ?? this.danger,
      border: border ?? this.border,
    );
  }

  @override
  StudyFlowColors lerp(ThemeExtension<StudyFlowColors>? other, double t) {
    if (other is! StudyFlowColors) {
      return this;
    }
    return StudyFlowColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

extension StudyFlowColorsContext on BuildContext {
  StudyFlowColors get studyColors {
    final colors = Theme.of(this).extension<StudyFlowColors>();
    assert(colors != null, 'StudyFlowColors is missing from ThemeData');
    return colors!;
  }
}
