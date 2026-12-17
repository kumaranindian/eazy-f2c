import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/shared/utils/validators.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/authentication/models/user_model.dart';
import 'package:f2c/features/authentication/models/user_role.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class UserCreatePage extends ConsumerStatefulWidget {
  const UserCreatePage({super.key});

  @override
  ConsumerState<UserCreatePage> createState() => _UserCreatePageState();
}

class _UserCreatePageState extends ConsumerState<UserCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _alternativeMobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  UserRole _selectedRole = UserRole.admin;
  bool _isActive = true;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _alternativeMobileController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleCreateUser() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isLoading = true);

      try {
        final currentUser = await ref.read(currentUserProvider.future);
        if (currentUser == null) {
          throw Exception('No current user found');
        }

        final userRepo = ref.read(userRepositoryProvider);

        final newUser = UserModel(
          id: '',
          name: _nameController.text.trim(),
          username: _usernameController.text.trim().toLowerCase(),
          email: _emailController.text.trim(),
          mobile: _mobileController.text.trim(),
          alternativeMobile: _alternativeMobileController.text.trim().isEmpty
              ? null
              : _alternativeMobileController.text.trim(),
          role: _selectedRole,
          branchId: null,
          hubId: null,
          profileImage: null,
          isActive: _isActive,
          isDeleted: false,
          passwordChanged: false,
          lastLogin: null,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          createdBy: currentUser.id,
          updatedBy: currentUser.id,
        );

        await userRepo.createUser(
          newUser,
          _passwordController.text,
          currentUser.id,
        );

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User created successfully'),
            backgroundColor: Colors.green,
          ),
        );

        context.go(RouteNames.adminUsers);
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentUserProvider);
    
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(RouteNames.adminUsers),
        ),
        title: const Text('Create User'),
      ),
      body: currentUserAsync.when(
        data: (currentUser) {
          if (currentUser == null) {
            return const AppEmptyState(
              icon: Icons.person_off_outlined,
              title: 'User not found',
            );
          }

          // Filter roles based on current user permissions
          final availableRoles = UserRole.values.where((role) {
            // Only super admin can create super admin users
            if (role == UserRole.superAdmin) {
              return currentUser.role.canManageUsers;
            }
            return true;
          }).toList();

          return AppPage(
            maxWidth: 840,
            child: Form(
              key: _formKey,
              child: AppSectionCard(
                icon: Icons.person_add_alt_1_outlined,
                title: 'New user',
                subtitle: 'The user must change the temporary password on first login.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppFormSectionLabel('Role'),
                    DropdownButtonFormField<UserRole>(
                      value: _selectedRole,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Role',
                        prefixIcon: Icon(Icons.badge_outlined, size: 20),
                        helperText: 'Select user role and permissions',
                      ),
                      items: availableRoles.map((role) {
                        return DropdownMenuItem(
                          value: role,
                          child: Text(role.displayName),
                        );
                      }).toList(),
                      onChanged: _isLoading
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _selectedRole = value);
                              }
                            },
                      validator: (value) =>
                          value == null ? ValidationMessages.roleRequired : null,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const AppFormSectionLabel('Profile'),
                    AppFormGrid(
                      children: [
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            prefixIcon: Icon(Icons.person_outline, size: 20),
                          ),
                          validator: Validators.validateName,
                          enabled: !_isLoading,
                        ),
                        TextFormField(
                          controller: _usernameController,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            prefixIcon: Icon(Icons.account_circle_outlined, size: 20),
                            helperText: 'Lowercase, no spaces, 5-30 characters',
                          ),
                          validator: Validators.validateUsername,
                          enabled: !_isLoading,
                        ),
                        AppFormGridItem(
                          fullWidth: true,
                          child: TextFormField(
                            controller: _emailController,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined, size: 20),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: Validators.validateEmail,
                            enabled: !_isLoading,
                          ),
                        ),
                        TextFormField(
                          controller: _mobileController,
                          decoration: const InputDecoration(
                            labelText: 'Mobile',
                            prefixIcon: Icon(Icons.phone_outlined, size: 20),
                          ),
                          keyboardType: TextInputType.phone,
                          validator: Validators.validateMobile,
                          enabled: !_isLoading,
                        ),
                        TextFormField(
                          controller: _alternativeMobileController,
                          decoration: const InputDecoration(
                            labelText: 'Alternative Mobile (Optional)',
                            prefixIcon: Icon(Icons.phone_android_outlined, size: 20),
                          ),
                          keyboardType: TextInputType.phone,
                          enabled: !_isLoading,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const AppFormSectionLabel('Sign-in'),
                    AppFormGrid(
                      children: [
                        TextFormField(
                          controller: _passwordController,
                          decoration: InputDecoration(
                            labelText: 'Temporary Password',
                            prefixIcon: const Icon(Icons.lock_outline, size: 20),
                            helperText: '8+ chars, uppercase, lowercase, number, special char',
                            helperMaxLines: 2,
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() => _obscurePassword = !_obscurePassword);
                              },
                            ),
                          ),
                          obscureText: _obscurePassword,
                          validator: Validators.validatePassword,
                          enabled: !_isLoading,
                        ),
                        TextFormField(
                          controller: _confirmPasswordController,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: const Icon(Icons.lock_outline, size: 20),
                            suffixIcon: IconButton(
                              tooltip: _obscureConfirmPassword
                                  ? 'Show password'
                                  : 'Hide password',
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(
                                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                                );
                              },
                            ),
                          ),
                          obscureText: _obscureConfirmPassword,
                          validator: (value) => Validators.validateConfirmPassword(
                            _passwordController.text,
                            value,
                          ),
                          enabled: !_isLoading,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SwitchListTile(
                        title: const Text('Active'),
                        subtitle: const Text('User can login'),
                        value: _isActive,
                        onChanged: _isLoading
                            ? null
                            : (value) {
                                setState(() => _isActive = value);
                              },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const Divider(),
                    const SizedBox(height: AppSpacing.lg),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final button = ElevatedButton(
                          onPressed: _isLoading ? null : _handleCreateUser,
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Create User'),
                        );
                        return constraints.maxWidth < 480
                            ? button
                            : Align(alignment: Alignment.centerRight, child: button);
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, stack) => AppErrorState(message: 'Error: $error'),
      ),
    );
  }
}
