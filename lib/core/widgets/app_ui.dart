/// F2C design system — import this one file in presentation code:
///
/// ```dart
/// import 'package:f2c/core/widgets/app_ui.dart';
/// ```
///
/// Tokens: [AppColors], [AppSpacing], [AppRadius], [AppShadows], [AppTone].
/// Layout: [AppPage], [AppPageHeader], [AppSectionCard], [AppSurface].
/// Data: [AppStatCard], [AppStatGrid], [AppDataTable], [AppTableColumn].
/// Feedback: [AppEmptyState], [AppErrorState], [AppLoadingState],
///   [AppStatusBadge], [AppAvatar].
/// Forms/dialogs: [AppDialog], [AppFormGrid], [AppFormGridItem],
///   [AppFormSectionLabel].
/// Toolbars: [AppToolbar], [AppSearchField], [AppFilterChip].
/// Responsive: `context.isPhone / isMobile / isTablet / isDesktop`,
///   `context.responsive(...)`, `context.pagePadding`, [ResponsiveBreakpoints].
library;

export 'package:f2c/core/theme/app_tokens.dart';
export 'package:f2c/core/widgets/responsive_breakpoints.dart';
export 'package:f2c/core/widgets/ui/app_data_table.dart';
export 'package:f2c/core/widgets/ui/app_dialog.dart';
export 'package:f2c/core/widgets/ui/app_horizontal_scroller.dart';
export 'package:f2c/core/widgets/ui/app_page.dart';
export 'package:f2c/core/widgets/ui/app_states.dart';
export 'package:f2c/core/widgets/ui/app_stats.dart';
export 'package:f2c/core/widgets/ui/app_toolbar.dart';
