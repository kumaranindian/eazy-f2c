import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/f2c_logo.dart';
import 'package:f2c/features/authentication/models/login_request.dart';
import 'package:f2c/features/authentication/providers/login_provider.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:f2c/features/authentication/providers/system_setup_provider.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _rememberMe = false;
  bool _obscurePassword = true;
  bool _isAdminLogin = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() {
    if (_formKey.currentState?.validate() ?? false) {
      final request = LoginRequest(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        rememberMe: _rememberMe,
      );

      ref.read(loginProvider.notifier).login(request);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginProvider);
    final systemSetupCheck = ref.watch(systemSetupCheckProvider);
    final size = MediaQuery.of(context).size;
    final isDesktop = AuthSplitLayout.isWide(size.width);
    final theme = Theme.of(context);

    // Show loading while checking system setup
    if (systemSetupCheck.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: AppLoadingState(),
      );
    }

    // Redirect immediately if setup is needed
    if (systemSetupCheck.value == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(RouteNames.firstUserSetup);
        }
      });
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: AppLoadingState(),
      );
    }

    ref.listen<LoginState>(loginProvider, (previous, next) {
      if (next is LoginSuccess) {
        ref.invalidate(currentSessionProvider);
        Future.microtask(() {
          if (context.mounted) {
            context.go(next.user.role.dashboardRoute);
          }
        });
      } else if (next is LoginError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.message),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AuthSplitLayout(
        footer: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 14, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Your data is secure with us. We never share your information.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome Back!',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Login to your account',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (isDesktop)
                  TextButton.icon(
                    onPressed: () {},
                    style: TextButton.styleFrom(foregroundColor: AppColors.textTertiary),
                    icon: const Icon(Icons.language, size: 16),
                    label: const Text('English'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Container(
              decoration: BoxDecoration(
                color: AppColors.neutralSoft,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: _buildRoleTab(
                      'Admin / Staff',
                      Icons.admin_panel_settings_outlined,
                      _isAdminLogin,
                      () => setState(() => _isAdminLogin = true),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _buildRoleTab(
                      'Customer',
                      Icons.person_outline,
                      !_isAdminLogin,
                      () => setState(() => _isAdminLogin = false),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthFieldLabel('Username'),
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      hintText: 'Enter username',
                      prefixIcon: Icon(Icons.person_outline, size: 20),
                    ),
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Username is required';
                      }
                      return null;
                    },
                    enabled: loginState is! LoginLoading,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const AuthFieldLabel('Password'),
                  TextFormField(
                    controller: _passwordController,
                    decoration: InputDecoration(
                      hintText: 'Enter password',
                      prefixIcon: const Icon(Icons.lock_outline, size: 20),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                    ),
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Password is required';
                      }
                      return null;
                    },
                    enabled: loginState is! LoginLoading,
                    onFieldSubmitted: (_) => _handleLogin(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            SizedBox(
                              height: 20,
                              width: 20,
                              child: Checkbox(
                                value: _rememberMe,
                                onChanged: loginState is LoginLoading
                                    ? null
                                    : (value) {
                                        setState(() {
                                          _rememberMe = value ?? false;
                                        });
                                      },
                                activeColor: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                'Remember me',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: loginState is LoginLoading
                            ? null
                            : () {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Contact administrator to reset password',
                                    ),
                                    behavior:
                                        SnackBarBehavior.floating,
                                  ),
                                );
                              },
                        child: const Text('Forgot Password?'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  ElevatedButton(
                    onPressed: loginState is LoginLoading
                        ? null
                        : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: loginState is LoginLoading
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('Signing in...'),
                            ],
                          )
                        : const Text('Login'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleTab(
    String label,
    IconData icon,
    bool isSelected,
    VoidCallback onTap,
  ) {
    final color = isSelected ? AppColors.primary : AppColors.textTertiary;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            boxShadow: isSelected ? AppShadows.sm : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? AppColors.textPrimary : AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared frame for the authentication screens (login, first-run setup,
/// change password).
///
///  * Desktop (>= 1200px): split screen. Left: Farm2Community brand panel on
///    a subtle green gradient. Right: the form in a card, at most
///    [maxFormWidth] wide.
///  * Tablet / phone: a single centred card with a compact logo header.
class AuthSplitLayout extends StatelessWidget {
  const AuthSplitLayout({
    required this.child,
    super.key,
    this.maxFormWidth = 420,
    this.footer,
  });

  /// Contents of the form card.
  final Widget child;
  final double maxFormWidth;

  /// Optional small print shown under the card.
  final Widget? footer;

  static bool isWide(double width) => ResponsiveBreakpoints.isDesktop(width);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = isWide(constraints.maxWidth);
        final isPhone = ResponsiveBreakpoints.isPhone(constraints.maxWidth);

        final card = Container(
          padding: EdgeInsets.all(isPhone ? AppSpacing.xl : AppSpacing.xxl),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.md,
          ),
          child: child,
        );

        final formColumn = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxFormWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!wide) ...[
                const _AuthCompactBrand(),
                const SizedBox(height: AppSpacing.xl),
              ],
              card,
              if (footer != null) ...[
                const SizedBox(height: AppSpacing.lg),
                footer!,
              ],
            ],
          ),
        );

        final formPane = SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? AppSpacing.xxxl : (isPhone ? AppSpacing.lg : AppSpacing.xl),
                vertical: wide ? AppSpacing.xxxl : AppSpacing.xxl,
              ),
              child: formColumn,
            ),
          ),
        );

        if (!wide) {
          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.primarySubtle, AppColors.background],
              ),
            ),
            child: SizedBox.expand(child: formPane),
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(flex: 5, child: _AuthBrandPanel()),
            Expanded(
              flex: 6,
              child: ColoredBox(color: AppColors.background, child: formPane),
            ),
          ],
        );
      },
    );
  }
}

/// Label shown above an auth form field.
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}

class _AuthLogoMark extends StatelessWidget {
  const _AuthLogoMark({this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      child: F2CLogo(size: size * 0.72, color: AppColors.primary),
    );
  }
}

/// Logo + name shown above the card on tablet and phone.
class _AuthCompactBrand extends StatelessWidget {
  const _AuthCompactBrand();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _AuthLogoMark(size: 64),
        const SizedBox(height: AppSpacing.md),
        Text(
          AppConstants.appFullName,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.primaryHover,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Bringing freshness from farms to your home',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// Left half of the desktop auth layout.
class _AuthBrandPanel extends StatelessWidget {
  const _AuthBrandPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primarySubtle, AppColors.primarySoft],
        ),
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soft decorative shapes; purely visual.
          Positioned(
            top: -120,
            right: -100,
            child: _softCircle(320),
          ),
          Positioned(
            bottom: -140,
            left: -80,
            child: _softCircle(360),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxxl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const _AuthLogoMark(size: 44),
                              const SizedBox(width: AppSpacing.md),
                              Text(
                                AppConstants.appName,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryHover,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          const SizedBox(height: AppSpacing.xxl),
                          Text(
                            AppConstants.appFullName.toUpperCase(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.primary,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: Text(
                              'Bringing freshness from farms to your home.',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontSize: 34,
                                height: 1.2,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Text(
                              'Farm2Community connects local farmers directly with '
                              'the communities they feed: order fresh produce, '
                              'track every delivery and support the people who '
                              'grow your food.',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: AppColors.textSecondary,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxl),
                          const _BrandFeature(
                            icon: Icons.eco_outlined,
                            title: 'Fresh & healthy',
                            message: 'Seasonal produce, straight from the farm.',
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          const _BrandFeature(
                            icon: Icons.agriculture_outlined,
                            title: 'Support farmers',
                            message: 'Buy directly from local growers.',
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          const _BrandFeature(
                            icon: Icons.home_outlined,
                            title: 'Direct to home',
                            message: 'Delivered to your community on schedule.',
                          ),
                          const Spacer(),
                          const SizedBox(height: AppSpacing.xxl),
                          Text(
                            '© ${AppConstants.appFullName}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static Widget _softCircle(double size) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

class _BrandFeature extends StatelessWidget {
  const _BrandFeature({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(message, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
