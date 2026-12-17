import 'package:flutter/widgets.dart';

/// Centralized breakpoints for every responsive layout in the app.
///
///  * phone   : `< 600`  (single column, bottom sheets, full-screen dialogs)
///  * mobile  : `< 768`  (admin shell uses a drawer instead of a sidebar)
///  * tablet  : `768 – 1199` (admin shell uses a collapsed icon rail)
///  * desktop : `>= 1200` (full sidebar, multi-column content)
class ResponsiveBreakpoints {
  ResponsiveBreakpoints._();

  static const double phoneMax = 600;
  static const double tabletMin = 768;
  static const double desktopMin = 1200;

  /// Widest a content column should grow on very large monitors.
  static const double contentMaxWidth = 1440;

  static bool isPhone(double width) => width < phoneMax;

  static bool isMobile(double width) => width < tabletMin;

  static bool isTablet(double width) =>
      width >= tabletMin && width < desktopMin;

  static bool isDesktop(double width) => width >= desktopMin;
}

/// Convenience accessors so widgets can write `context.isMobile`.
///
/// These read the *screen* width. Inside a pane whose width differs from the
/// screen (e.g. content next to a sidebar), prefer a `LayoutBuilder` and the
/// static [ResponsiveBreakpoints] helpers on `constraints.maxWidth`.
extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  bool get isPhone => ResponsiveBreakpoints.isPhone(screenWidth);
  bool get isMobile => ResponsiveBreakpoints.isMobile(screenWidth);
  bool get isTablet => ResponsiveBreakpoints.isTablet(screenWidth);
  bool get isDesktop => ResponsiveBreakpoints.isDesktop(screenWidth);

  /// Picks a value for the current screen size. [tablet] falls back to
  /// [desktop].
  T responsive<T>({required T mobile, T? tablet, required T desktop}) {
    if (isMobile) return mobile;
    if (isTablet) return tablet ?? desktop;
    return desktop;
  }

  /// Standard outer padding for a page body.
  EdgeInsets get pagePadding => EdgeInsets.all(
        responsive<double>(mobile: 16, tablet: 24, desktop: 32),
      );

  /// Standard gap between sections of a page.
  double get sectionGap => responsive<double>(mobile: 16, tablet: 20, desktop: 24);
}
