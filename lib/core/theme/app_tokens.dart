import 'package:flutter/material.dart';

/// Design tokens for the F2C UI.
///
/// Every screen should pull colors, spacing and radii from here (or from
/// `Theme.of(context)`) instead of hardcoding `Colors.green[700]`,
/// `Colors.grey[600]`, magic paddings, etc. That is what keeps the admin,
/// super-admin and customer experiences visually consistent.
class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF15803D);
  static const Color primaryHover = Color(0xFF166534);
  static const Color primarySoft = Color(0xFFDCFCE7);
  static const Color primarySubtle = Color(0xFFF0FDF4);
  static const Color accent = Color(0xFFEA580C);
  static const Color accentSoft = Color(0xFFFFEDD5);

  // Neutrals (slate-ish, the usual SaaS dashboard palette)
  static const Color background = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF9FAFB);
  static const Color border = Color(0xFFE4E7EC);
  static const Color borderStrong = Color(0xFFD0D5DD);
  static const Color textPrimary = Color(0xFF101828);
  static const Color textSecondary = Color(0xFF475467);
  static const Color textTertiary = Color(0xFF667085);
  static const Color textMuted = Color(0xFF98A2B3);

  // Semantic
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFD97706);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorSoft = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF2563EB);
  static const Color infoSoft = Color(0xFFDBEAFE);
  static const Color purple = Color(0xFF7C3AED);
  static const Color purpleSoft = Color(0xFFEDE9FE);
  static const Color neutral = Color(0xFF64748B);
  static const Color neutralSoft = Color(0xFFF1F5F9);

  /// Sidebar (admin shell)
  static const Color sidebar = Color(0xFF0F172A);
  static const Color sidebarText = Color(0xFFCBD5E1);
  static const Color sidebarMuted = Color(0xFF64748B);
  static const Color sidebarActive = Color(0xFF1E293B);
}

/// 4-pt spacing scale.
class AppSpacing {
  AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

class AppRadius {
  AppRadius._();

  static const double sm = 6;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 16;
  static const double pill = 999;

  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
  static final BorderRadius xlAll = BorderRadius.circular(xl);
}

class AppShadows {
  AppShadows._();

  /// Subtle elevation for cards that need to lift off the background.
  static const List<BoxShadow> sm = [
    BoxShadow(
      color: Color(0x0D101828),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  /// Popovers, sticky bars, floating summaries.
  static const List<BoxShadow> md = [
    BoxShadow(
      color: Color(0x14101828),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x08101828),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];
}

/// A tone is a matched foreground/background pair used for badges, stat
/// icons and status chips so every status colour looks the same everywhere.
@immutable
class AppTone {
  const AppTone(this.foreground, this.background);

  final Color foreground;
  final Color background;

  static const AppTone primary = AppTone(AppColors.primary, AppColors.primarySoft);
  static const AppTone success = AppTone(AppColors.success, AppColors.successSoft);
  static const AppTone warning = AppTone(AppColors.warning, AppColors.warningSoft);
  static const AppTone error = AppTone(AppColors.error, AppColors.errorSoft);
  static const AppTone info = AppTone(AppColors.info, AppColors.infoSoft);
  static const AppTone purple = AppTone(AppColors.purple, AppColors.purpleSoft);
  static const AppTone accent = AppTone(AppColors.accent, AppColors.accentSoft);
  static const AppTone neutral = AppTone(AppColors.neutral, AppColors.neutralSoft);

  /// Maps a legacy `Colors.xxx` (as used throughout older screens) to the
  /// closest tone, so existing colour choices can be routed through the
  /// design system without rethinking each one.
  static AppTone fromColor(Color color) {
    final c = color.toARGB32();
    if (c == Colors.green.toARGB32() || c == AppColors.success.toARGB32() || c == AppColors.primary.toARGB32()) {
      return success;
    }
    if (c == Colors.blue.toARGB32() || c == AppColors.info.toARGB32()) return info;
    if (c == Colors.red.toARGB32() || c == AppColors.error.toARGB32()) return error;
    if (c == Colors.orange.toARGB32() || c == Colors.amber.toARGB32() || c == AppColors.warning.toARGB32()) {
      return warning;
    }
    if (c == Colors.purple.toARGB32() || c == Colors.deepPurple.toARGB32() || c == Colors.indigo.toARGB32()) {
      return purple;
    }
    if (c == Colors.teal.toARGB32() || c == Colors.cyan.toARGB32()) {
      return const AppTone(Color(0xFF0D9488), Color(0xFFCCFBF1));
    }
    if (c == Colors.grey.toARGB32() || c == Colors.blueGrey.toARGB32()) return neutral;
    return AppTone(color, color.withValues(alpha: 0.12));
  }
}
