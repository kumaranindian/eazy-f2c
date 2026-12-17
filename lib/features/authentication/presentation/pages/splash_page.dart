import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:f2c/core/config/app_config.dart';
import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/f2c_logo.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:f2c/features/authentication/providers/system_setup_provider.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> with TickerProviderStateMixin {
  late AnimationController _scaleController;
  late AnimationController _fadeController;
  late AnimationController _rotateController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _rotateAnimation;

  @override
  void initState() {
    super.initState();
    
    // Scale animation for logo
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _scaleAnimation = CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    );
    
    // Fade animation for text
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
    
    // Rotate animation for loading indicator
    _rotateController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _rotateAnimation = CurvedAnimation(
      parent: _rotateController,
      curve: Curves.easeInOut,
    );
    
    // Start animations
    _scaleController.forward();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _fadeController.forward();
    });
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) _rotateController.repeat(reverse: true);
    });
    
    _checkSession();
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _fadeController.dispose();
    _rotateController.dispose();
    super.dispose();
  }


  Future<void> _checkSession() async {
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    final needsSetup = await ref.read(systemSetupCheckProvider.future);

    if (!mounted) return;

    if (needsSetup) {
      context.go(RouteNames.firstUserSetup);
      return;
    }

    final session = await ref.read(currentSessionProvider.future);

    if (!mounted) return;

    if (session != null) {
      context.go(session.role.dashboardRoute);
    } else {
      context.go(RouteNames.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.primarySubtle, AppColors.background],
          ),
        ),
        child: SizedBox.expand(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animated F2C logo on a softly pulsing halo
                    SizedBox(
                      width: 168,
                      height: 168,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          FadeTransition(
                            opacity: _rotateAnimation,
                            child: Container(
                              width: 168,
                              height: 168,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primarySoft,
                              ),
                            ),
                          ),
                          ScaleTransition(
                            scale: _scaleAnimation,
                            child: Container(
                              width: 120,
                              height: 120,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(color: AppColors.border),
                                boxShadow: AppShadows.md,
                              ),
                              child: const F2CLogo(
                                size: 84,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    // Animated app name
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: Text(
                        AppConstants.appFullName,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppColors.primaryHover,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    // Subtle loading indicator
                    SizedBox(
                      width: 160,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: const LinearProgressIndicator(
                          minHeight: 4,
                          backgroundColor: AppColors.primarySoft,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    // Version text
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: Text(
                        'Version ${AppConfig.instance.fullVersion}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (AppConfig.instance.environment.showEnvironmentBadge) ...[
                      const SizedBox(height: AppSpacing.sm),
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: AppStatusBadge(
                          label: AppConfig.instance.environmentName,
                          tone: AppTone.warning,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
