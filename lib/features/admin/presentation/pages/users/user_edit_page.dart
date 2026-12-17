import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/shared/utils/validators.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/authentication/models/user_model.dart';
import 'package:f2c/features/authentication/models/user_role.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final userDetailProvider = FutureProvider.family<UserModel, String>((ref, userId) async {
  final userRepo = ref.watch(userRepositoryProvider);
  return await userRepo.getUserById(userId);
});

class UserEditPage extends ConsumerStatefulWidget {
  const UserEditPage({
    super.key,
    required this.userId,
  });

  final String userId;

  @override
  ConsumerState<UserEditPage> createState() => _UserEditPageState();
}

class _UserEditPageState extends ConsumerState<UserEditPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _alternativeMobileController = TextEditingController();

  UserRole? _selectedRole;
  bool _isActive = true;
  bool _isLoading = false;
  UserModel? _originalUser;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _alternativeMobileController.dispose();
    super.dispose();
  }

  void _initializeForm(UserModel user) {
    if (_originalUser == null) {
      _originalUser = user;
      _nameController.text = user.name;
      _mobileController.text = user.mobile;
      _alternativeMobileController.text = user.alternativeMobile ?? '';
      _selectedRole = user.role;
      _isActive = user.isActive;
    }
  }

  Future<void> _handleUpdateUser() async {
    if (_formKey.currentState?.validate() ?? false) {
      if (_originalUser == null) return;

      setState(() => _isLoading = true);

      try {
        final currentUser = await ref.read(currentUserProvider.future);
        if (currentUser == null) {
          throw Exception('No current user found');
        }

        final userRepo = ref.read(userRepositoryProvider);

        final updatedUser = _originalUser!.copyWith(
          name: _nameController.text.trim(),
          mobile: _mobileController.text.trim(),
          alternativeMobile: _alternativeMobileController.text.trim().isEmpty
              ? null
              : _alternativeMobileController.text.trim(),
          role: _selectedRole!,
          isActive: _isActive,
          updatedAt: DateTime.now(),
          updatedBy: currentUser.id,
        );

        await userRepo.updateUser(updatedUser, currentUser.id);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User updated successfully'),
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
    final userAsync = ref.watch(userDetailProvider(widget.userId));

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
        title: const Text('Edit User'),
      ),
      body: userAsync.when(
        data: (user) {
          _initializeForm(user);

          return AppPage(
            maxWidth: 840,
            child: Form(
              key: _formKey,
              child: AppSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AppAvatar(
                          name: user.name,
                          imageUrl: user.profileImage,
                          size: 56,
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@${user.username}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const Divider(),
                    const SizedBox(height: AppSpacing.xl),
                    const AppFormSectionLabel('Details'),
                    AppFormGrid(
                      children: [
                        AppFormGridItem(
                          fullWidth: true,
                          child: DropdownButtonFormField<UserRole>(
                            value: _selectedRole,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Role',
                              prefixIcon: Icon(Icons.badge_outlined, size: 20),
                            ),
                            items: UserRole.values.map((role) {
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
                        ),
                        AppFormGridItem(
                          fullWidth: true,
                          child: TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Full Name',
                              prefixIcon: Icon(Icons.person_outline, size: 20),
                            ),
                            validator: Validators.validateName,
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
                          onPressed: _isLoading ? null : _handleUpdateUser,
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Update User'),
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
        error: (error, stack) => AppErrorState(
          message: 'Error: $error',
          onRetry: () => ref.invalidate(userDetailProvider(widget.userId)),
        ),
      ),
    );
  }
}
