import 'package:f2c/core/widgets/app_ui.dart';
import 'package:flutter/material.dart';

class ComingSoonBanner extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;

  const ComingSoonBanner({
    super.key,
    required this.title,
    this.description = 'This feature is under development and will be available soon.',
    this.icon = Icons.construction_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 600;

        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(narrow ? AppSpacing.lg : AppSpacing.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AppSurface(
                padding: EdgeInsets.symmetric(
                  horizontal: narrow ? AppSpacing.xl : AppSpacing.xxxl,
                  vertical: narrow ? AppSpacing.xxl : AppSpacing.xxxl,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.warningSoft,
                        borderRadius: AppRadius.xlAll,
                      ),
                      child: Icon(
                        icon,
                        size: 34,
                        color: AppColors.warning,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const AppStatusBadge(
                      label: 'COMING SOON',
                      tone: AppTone.warning,
                      icon: Icons.schedule_outlined,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      title,
                      style: (narrow
                              ? theme.textTheme.titleLarge
                              : theme.textTheme.headlineSmall)
                          ?.copyWith(fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const Divider(),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.notifications_none_outlined,
                          size: 18,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            'Stay tuned for updates!',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
