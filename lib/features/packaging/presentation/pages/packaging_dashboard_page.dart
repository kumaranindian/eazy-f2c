import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/f2c_logo.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';

class PackagingDashboardPage extends ConsumerWidget {
  const PackagingDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.primarySubtle,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: const F2CLogo(size: 24, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            const Flexible(
              child: Text(
                'Packaging Dashboard',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final authRepo = ref.read(authRepositoryProvider);
              await authRepo.logout();
              ref.invalidate(currentSessionProvider);
              if (context.mounted) {
                context.go(RouteNames.login);
              }
            },
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: userAsync.when(
        data: (user) {
          if (user == null) {
            return const AppEmptyState(
              icon: Icons.person_off_outlined,
              title: 'User not found',
            );
          }

          return AppPage(
            maxWidth: 960,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSurface(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Row(
                    children: [
                      AppAvatar(
                        name: user.name,
                        imageUrl: user.avatarUrl,
                        size: 56,
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome, ${user.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AppStatusBadge(
                              label: user.displayRole,
                              tone: AppTone.primary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.sectionGap),
                const AppSectionCard(
                  title: 'Packaging Tasks',
                  icon: Icons.inventory_2_outlined,
                  child: AppEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Coming soon',
                    message: 'Assigned packaging orders will appear here',
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, stack) => AppErrorState(message: 'Error: $error'),
      ),
    );
  }
}
