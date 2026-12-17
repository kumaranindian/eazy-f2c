import 'package:flutter/material.dart';

import 'package:f2c/core/theme/app_tokens.dart';

/// KPI tile: icon, label, big value and an optional caption/trend.
///
/// [color] accepts either a design-token colour or a legacy `Colors.xxx`;
/// it is normalised to an [AppTone] so every stat card looks the same.
class AppStatCard extends StatelessWidget {
  const AppStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = AppColors.primary,
    this.caption,
    this.onTap,
    this.selected = false,
    this.footer,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? caption;
  final VoidCallback? onTap;
  final bool selected;

  /// Optional extra content under the value (e.g. active/inactive split).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final tone = AppTone.fromColor(color);
    final theme = Theme.of(context);

    final card = Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: selected ? tone.foreground : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tone.background,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(icon, size: 20, color: tone.foreground),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 26,
              ),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              caption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.sm),
            footer!,
          ],
        ],
      ),
    );

    if (onTap == null) return card;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgAll,
        child: card,
      ),
    );
  }
}

/// Responsive grid of [AppStatCard]s (or any tiles). Columns are derived
/// from the available width, so 5 cards become 5→3→2→1 columns as the
/// screen narrows, without squeezing.
class AppStatGrid extends StatelessWidget {
  const AppStatGrid({
    super.key,
    required this.children,
    this.minTileWidth = 200,
    this.maxColumns,
    this.spacing = AppSpacing.lg,
  });

  final List<Widget> children;
  final double minTileWidth;
  final int? maxColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        var columns = ((width + spacing) / (minTileWidth + spacing)).floor();
        // Phones: two compact tiles per row reads better than one tall stack.
        if (width < 600 && width >= 320 && children.length > 1) columns = 2;
        columns = columns.clamp(1, maxColumns ?? children.length);
        final tileWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }
}
