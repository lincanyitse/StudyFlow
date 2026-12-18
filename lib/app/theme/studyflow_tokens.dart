/// Spacing, radius, and layout sizes from the UI guidelines.
abstract final class StudyFlowTokens {
  static const double space4 = 4;
  static const double space8 = 8;
  static const double space12 = 12;
  static const double space16 = 16;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space32 = 32;

  static const double radiusControl = 8;
  static const double radiusCard = 14;
  static const double radiusPanel = 18;

  static const double sidebarWidth = 240;
  static const double narrowSidebarWidth = 88;
  static const double contentMaxWidth = 1200;
  static const double buttonHeight = 44;
  static const double mobileBarHeight = 72;

  /// Mobile is below this width. Tablet starts here.
  static const double tablet = 720;

  /// Desktop starts here. Tablet is the range below it.
  static const double desktop = 1024;
}

enum StudyFlowLayout { mobile, tablet, desktop }

StudyFlowLayout layoutForWidth(double width) {
  if (width >= StudyFlowTokens.desktop) {
    return StudyFlowLayout.desktop;
  }
  if (width >= StudyFlowTokens.tablet) {
    return StudyFlowLayout.tablet;
  }
  return StudyFlowLayout.mobile;
}
