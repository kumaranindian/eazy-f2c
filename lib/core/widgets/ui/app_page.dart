import 'package:flutter/material.dart';

import 'package:f2c/core/theme/app_tokens.dart';
import 'package:f2c/core/widgets/responsive_breakpoints.dart';

/// Standard body for a page or admin tab: responsive padding, a max content
/// width on very wide screens, and (optionally) vertical scrolling.
///
/// Use [scrollable] = false when the page has its own `Expanded` list/table
/// that must fill the remaining height; the [child] then receives bounded
/// constraints.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.child,
    this.scrollable = true,
    this.maxWidth = ResponsiveBreakpoints.contentMaxWidth,
    this.padding,
  });

  final Widget child;
  final bool scrollable;
  final double maxWidth;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? context.pagePadding,
      child: child,
    );

    final constrained = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: content,
      ),
    );

    if (!scrollable) return constrained;

    return SingleChildScrollView(child: constrained);
  }
}

/// Page title row: title + optional subtitle/breadcrumb on the left, actions
/// on the right. On narrow screens the actions wrap below the title so
/// nothing overflows.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.breadcrumbs,
    this.actions = const [],
    this.leading,
  });

  final String title;
  final String? subtitle;

  /// e.g. `['Dashboard', 'Branch Management']`. Rendered above the title.
  final List<String>? breadcrumbs;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 640;

        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (breadcrumbs != null && breadcrumbs!.isNotEmpty) ...[
              _Breadcrumbs(items: breadcrumbs!),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              title,
              style: (narrow
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.headlineSmall)
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(subtitle!, style: theme.textTheme.bodyMedium),
            ],
          ],
        );

        final titleRow = leading == null
            ? titleBlock
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  leading!,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: titleBlock),
                ],
              );

        if (actions.isEmpty) return titleRow;

        final actionWrap = Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: narrow ? WrapAlignment.start : WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: actions,
        );

        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleRow,
              const SizedBox(height: AppSpacing.md),
              actionWrap,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleRow),
            const SizedBox(width: AppSpacing.lg),
            Flexible(child: actionWrap),
          ],
        );
      },
    );
  }
}

class _Breadcrumbs extends StatelessWidget {
  const _Breadcrumbs({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final isLast = i == items.length - 1;
      children.add(
        Text(
          items[i],
          style: style?.copyWith(
            color: isLast ? AppColors.textSecondary : AppColors.textMuted,
            fontWeight: isLast ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      );
      if (!isLast) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(Icons.chevron_right, size: 14, color: AppColors.textMuted),
          ),
        );
      }
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}

/// A titled section on a page (white surface, 1px border, rounded).
class AppSectionCard extends StatelessWidget {
  const AppSectionCard({
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    this.icon,
    required this.child,
    this.padding,
    this.headerPadding,
  });

  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? headerPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bodyPadding = padding ??
        EdgeInsets.all(context.responsive<double>(mobile: 16, desktop: 20));

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Padding(
              padding: headerPadding ??
                  EdgeInsets.fromLTRB(
                    bodyPadding.left,
                    bodyPadding.top,
                    bodyPadding.right,
                    AppSpacing.md,
                  ),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title!, style: theme.textTheme.titleMedium),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitle!, style: theme.textTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
            const Divider(),
          ],
          Padding(padding: bodyPadding, child: child),
        ],
      ),
    );
  }
}

/// Plain bordered surface without a header, for lists, tables and panels.
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.color = AppColors.surface,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
