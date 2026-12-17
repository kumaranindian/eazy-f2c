import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/authentication/models/user_model.dart';
import 'package:f2c/features/authentication/models/user_role.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

// Filter state providers
final usernameSearchProvider = StateProvider<String>((ref) => '');
final roleFilterProvider = StateProvider<UserRole?>((ref) => null);
final statusFilterProvider = StateProvider<bool?>((ref) => null);

final usersListProvider = FutureProvider<List<UserModel>>((ref) async {
  final userRepo = ref.watch(userRepositoryProvider);
  final allUsers = await userRepo.getAllUsers();

  // Get filter values
  final searchQuery = ref.watch(usernameSearchProvider).toLowerCase();
  final roleFilter = ref.watch(roleFilterProvider);
  final statusFilter = ref.watch(statusFilterProvider);

  // Apply filters
  return allUsers.where((user) {
    // Username search filter
    if (searchQuery.isNotEmpty) {
      if (!user.username.toLowerCase().contains(searchQuery) &&
          !user.name.toLowerCase().contains(searchQuery) &&
          !user.email.toLowerCase().contains(searchQuery)) {
        return false;
      }
    }

    // Role filter
    if (roleFilter != null && user.role != roleFilter) {
      return false;
    }

    // Status filter
    if (statusFilter != null && user.isActive != statusFilter) {
      return false;
    }

    return true;
  }).toList();
});

class UsersListPage extends ConsumerWidget {
  const UsersListPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(usersListProvider);

    if (embedded) {
      return _UsersListContent(usersAsync: usersAsync, embedded: true);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Users & Roles'),
      ),
      body: _UsersListContent(usersAsync: usersAsync),
    );
  }
}

/// Create/edit user dialogs: centred on wide screens, full-screen on phones.
Widget _userDialogFrame(BuildContext context, Widget child) {
  if (context.isPhone) {
    return Dialog.fullscreen(
      backgroundColor: AppColors.surface,
      child: SafeArea(child: child),
    );
  }
  return Dialog(
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.all(AppSpacing.xl),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
      child: child,
    ),
  );
}

void _showCreateUserDialogHelper(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => _userDialogFrame(
      context,
      const CreateUserDialogContent(),
    ),
  ).then((result) {
    if (result == true) {
      ref.invalidate(usersListProvider);
    }
  });
}

void _showEditUserDialog(BuildContext context, WidgetRef ref, UserModel user) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => _userDialogFrame(
      context,
      EditUserDialogContent(user: user),
    ),
  ).then((result) {
    if (result == true) {
      ref.invalidate(usersListProvider);
    }
  });
}

/// Badge tone per role, so roles are scannable in the table.
AppTone _roleTone(UserRole role) {
  switch (role) {
    case UserRole.superAdmin:
      return AppTone.purple;
    case UserRole.admin:
      return AppTone.info;
    case UserRole.packaging:
      return AppTone.accent;
    case UserRole.delivery:
      return const AppTone(Color(0xFF0D9488), Color(0xFFCCFBF1));
    case UserRole.farmer:
      return AppTone.success;
    case UserRole.customer:
      return AppTone.neutral;
  }
}

IconData _roleIcon(UserRole role) {
  switch (role) {
    case UserRole.superAdmin:
      return Icons.shield_outlined;
    case UserRole.admin:
      return Icons.admin_panel_settings_outlined;
    case UserRole.packaging:
      return Icons.inventory_2_outlined;
    case UserRole.delivery:
      return Icons.local_shipping_outlined;
    case UserRole.farmer:
      return Icons.agriculture_outlined;
    case UserRole.customer:
      return Icons.person_outline;
  }
}

Widget _roleBadge(UserModel user) => AppStatusBadge(
      label: user.displayRole,
      tone: _roleTone(user.role),
      icon: _roleIcon(user.role),
    );

Widget _statusBadge(UserModel user) => user.isActive
    ? const AppStatusBadge(label: 'Active', tone: AppTone.success)
    : const AppStatusBadge(label: 'Inactive', tone: AppTone.error);

String _formatLastLogin(DateTime? lastLogin) {
  if (lastLogin == null) return 'Never';
  return DateFormat('dd MMM yyyy, hh:mm a').format(lastLogin);
}

class _UsersListContent extends ConsumerWidget {
  const _UsersListContent({required this.usersAsync, this.embedded = false});

  final AsyncValue<List<UserModel>> usersAsync;

  /// Inside the admin shell a floating "Create User" button sits over the
  /// bottom-right corner, so leave room for it under the last row.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchQuery = ref.watch(usernameSearchProvider);
    final roleFilter = ref.watch(roleFilterProvider);
    final statusFilter = ref.watch(statusFilterProvider);

    final header = AppPageHeader(
      title: 'Users & Roles',
      subtitle: 'Manage staff accounts, roles and sign-in access',
      actions: [
        OutlinedButton.icon(
          onPressed: () => ref.invalidate(usersListProvider),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Refresh'),
        ),
        ElevatedButton.icon(
          onPressed: () => _showCreateUserDialogHelper(context, ref),
          icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
          label: const Text('Add User'),
        ),
      ],
    );

    final Widget body = usersAsync.when(
      data: (users) {
        final activeCount = users.where((u) => u.isActive).length;
        final hasFilters =
            searchQuery.isNotEmpty || roleFilter != null || statusFilter != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppStatGrid(
              minTileWidth: 200,
              children: [
                AppStatCard(
                  label: hasFilters ? 'Matching users' : 'Total users',
                  value: '${users.length}',
                  icon: Icons.group_outlined,
                  color: AppColors.info,
                ),
                AppStatCard(
                  label: 'Active',
                  value: '$activeCount',
                  icon: Icons.check_circle_outline,
                  color: AppColors.success,
                ),
                AppStatCard(
                  label: 'Inactive',
                  value: '${users.length - activeCount}',
                  icon: Icons.block_outlined,
                  color: AppColors.error,
                ),
              ],
            ),
            SizedBox(height: context.sectionGap),
            // Filter Section
            AppSurface(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: _buildFilters(
                ref,
                searchQuery: searchQuery,
                roleFilter: roleFilter,
                statusFilter: statusFilter,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            // Results Count
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${users.length} user${users.length != 1 ? 's' : ''} found',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
                if (hasFilters)
                  TextButton.icon(
                    onPressed: () {
                      ref.read(usernameSearchProvider.notifier).state = '';
                      ref.read(roleFilterProvider.notifier).state = null;
                      ref.read(statusFilterProvider.notifier).state = null;
                    },
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                    label: const Text('Clear Filters'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            // Users List
            AppDataTable<UserModel>(
              items: users,
              shrinkWrap: true,
              rowHeight: 64,
              cardBreakpoint: 760,
              empty: const AppSurface(
                child: AppEmptyState(
                  icon: Icons.search_off,
                  title: 'No users found',
                  message: 'Try adjusting your filters',
                ),
              ),
              mobileCardBuilder: (context, user) => _UserMobileCard(user: user),
              columns: [
                AppTableColumn(
                  label: 'User',
                  flex: 4,
                  cellBuilder: (context, user) => _UserIdentity(user: user),
                ),
                AppTableColumn(
                  label: 'Role',
                  flex: 2,
                  cellBuilder: (context, user) => _roleBadge(user),
                ),
                AppTableColumn(
                  label: 'Status',
                  flex: 2,
                  cellBuilder: (context, user) => _statusBadge(user),
                ),
                AppTableColumn(
                  label: 'Last login',
                  flex: 3,
                  cellBuilder: (context, user) => Text(
                    _formatLastLogin(user.lastLogin),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: user.lastLogin == null
                          ? AppColors.textMuted
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                AppTableColumn(
                  label: 'Actions',
                  width: 104,
                  isActions: true,
                  alignment: Alignment.centerRight,
                  cellBuilder: (context, user) => _UserActions(user: user),
                ),
              ],
            ),
          ],
        );
      },
      loading: () => const AppSurface(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: AppLoadingState(message: 'Loading users…'),
        ),
      ),
      error: (error, stack) => AppSurface(
        child: AppErrorState(
          title: 'Unable to load users',
          message: 'Error: $error',
          onRetry: () => ref.invalidate(usersListProvider),
        ),
      ),
    );

    return AppPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          SizedBox(height: context.sectionGap),
          body,
          if (embedded) const SizedBox(height: 72),
        ],
      ),
    );
  }

  Widget _buildFilters(
    WidgetRef ref, {
    required String searchQuery,
    required UserRole? roleFilter,
    required bool? statusFilter,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 720;
        final half = ((constraints.maxWidth - AppSpacing.sm) / 2).floorToDouble();

        // Search Bar
        final search = TextField(
          decoration: InputDecoration(
            hintText: 'Search by username, name, or email...',
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: searchQuery.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      ref.read(usernameSearchProvider.notifier).state = '';
                    },
                  )
                : null,
          ),
          onChanged: (value) {
            ref.read(usernameSearchProvider.notifier).state = value;
          },
        );

        // Role Filter
        final roleDropdown = SizedBox(
          width: narrow ? half : 200,
          child: DropdownButtonFormField<UserRole?>(
            value: roleFilter,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Role',
              prefixIcon: Icon(Icons.badge_outlined, size: 20),
            ),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('All Roles'),
              ),
              ...UserRole.values.where((role) => role != UserRole.customer && role != UserRole.farmer).map((role) {
                return DropdownMenuItem(
                  value: role,
                  child: Text(role.displayName, overflow: TextOverflow.ellipsis),
                );
              }),
            ],
            onChanged: (value) {
              ref.read(roleFilterProvider.notifier).state = value;
            },
          ),
        );

        // Status Filter
        final statusDropdown = SizedBox(
          width: narrow ? half : 180,
          child: DropdownButtonFormField<bool?>(
            value: statusFilter,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Status',
              prefixIcon: Icon(Icons.toggle_on_outlined, size: 20),
            ),
            items: const [
              DropdownMenuItem(
                value: null,
                child: Text('All Status'),
              ),
              DropdownMenuItem(
                value: true,
                child: Text('Active'),
              ),
              DropdownMenuItem(
                value: false,
                child: Text('Inactive'),
              ),
            ],
            onChanged: (value) {
              ref.read(statusFilterProvider.notifier).state = value;
            },
          ),
        );

        return AppToolbar(
          search: search,
          searchMaxWidth: 420,
          filters: [roleDropdown, statusDropdown],
        );
      },
    );
  }
}

/// Avatar + name + @username (+ email on wide rows).
class _UserIdentity extends StatelessWidget {
  const _UserIdentity({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppAvatar(
          name: user.name,
          imageUrl: user.profileImage,
          tone: _roleTone(user.role),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                user.email.isEmpty
                    ? '@${user.username}'
                    : '@${user.username} · ${user.email}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Phone layout for a user row.
class _UserMobileCard extends StatelessWidget {
  const _UserMobileCard({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _UserIdentity(user: user)),
              _UserActions(user: user, compact: true),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _roleBadge(user),
                _statusBadge(user),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_outlined,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'Last login: ${_formatLastLogin(user.lastLogin)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Row actions: a quick Edit button on wide rows plus the overflow menu.
class _UserActions extends ConsumerWidget {
  const _UserActions({required this.user, this.compact = false});

  final UserModel user;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 20),
            color: AppColors.textSecondary,
            onPressed: () => _onUserAction(context, ref, user, 'edit'),
          ),
        PopupMenuButton<String>(
          tooltip: 'More actions',
          icon: const Icon(Icons.more_vert, size: 20, color: AppColors.textSecondary),
          position: PopupMenuPosition.under,
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 20, color: AppColors.textSecondary),
                  SizedBox(width: AppSpacing.md),
                  Text('Edit'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'reset_password',
              child: Row(
                children: [
                  Icon(Icons.lock_reset, size: 20, color: AppColors.textSecondary),
                  SizedBox(width: AppSpacing.md),
                  Text('Reset Password'),
                ],
              ),
            ),
            PopupMenuItem(
              value: user.isActive ? 'deactivate' : 'activate',
              child: Row(
                children: [
                  Icon(
                    user.isActive ? Icons.block : Icons.check_circle_outline,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(user.isActive ? 'Deactivate' : 'Activate'),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                  SizedBox(width: AppSpacing.md),
                  Text('Delete', style: TextStyle(color: AppColors.error)),
                ],
              ),
            ),
          ],
          onSelected: (value) => _onUserAction(context, ref, user, value),
        ),
      ],
    );
  }
}

/// Handles a row action (menu item or the quick Edit button).
Future<void> _onUserAction(
  BuildContext context,
  WidgetRef ref,
  UserModel user,
  String value,
) async {
  final currentUser = await ref.read(currentUserProvider.future);
  if (currentUser == null) return;

  final userRepo = ref.read(userRepositoryProvider);

  try {
    switch (value) {
      case 'edit':
        _showEditUserDialog(context, ref, user);
        break;
      case 'reset_password':
        final tempPassword = await userRepo.resetPassword(
          user.id,
          currentUser.id,
        );
        if (context.mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Password Reset'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Temporary password has been generated:',
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    tempPassword,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'User must change this password on next login.',
                    style: TextStyle(color: AppColors.warning),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
        break;
      case 'activate':
        await userRepo.activateUser(user.id, currentUser.id);
        ref.invalidate(usersListProvider);
        break;
      case 'deactivate':
        await userRepo.deactivateUser(user.id, currentUser.id);
        ref.invalidate(usersListProvider);
        break;
      case 'delete':
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Confirm Delete'),
            content: Text(
              'Are you sure you want to delete ${user.name}?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (confirm == true) {
          await userRepo.deleteUser(user.id, currentUser.id);
          ref.invalidate(usersListProvider);
        }
        break;
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

/// Shared chrome for the create/edit user dialogs: header, scrolling body
/// and a footer with the actions.
class _UserDialogScaffold extends StatelessWidget {
  const _UserDialogScaffold({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onClose,
    required this.body,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onClose;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPhone = context.isPhone;
    final hPad = isPhone ? AppSpacing.lg : AppSpacing.xl;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dialog Header
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, AppSpacing.lg, AppSpacing.md, AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(icon, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, size: 20),
                onPressed: onClose,
              ),
            ],
          ),
        ),
        const Divider(),
        // Dialog Body
        Expanded(child: body),
        // Dialog Footer
        const Divider(),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: AppSpacing.lg),
          child: isPhone
              ? Row(
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.md),
                      Expanded(child: actions[i]),
                    ],
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.md),
                      actions[i],
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Bordered container for the "Active" switch inside the user forms.
Widget _activeSwitchFrame(Widget child) => Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );

class CreateUserDialogContent extends ConsumerStatefulWidget {
  const CreateUserDialogContent({super.key});

  @override
  ConsumerState<CreateUserDialogContent> createState() => _CreateUserDialogContentState();
}

class _CreateUserDialogContentState extends ConsumerState<CreateUserDialogContent> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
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
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleCreateUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userRepo = ref.read(userRepositoryProvider);
      final currentUser = await ref.read(currentUserProvider.future);

      if (currentUser == null) {
        throw Exception('Current user not found');
      }

      final newUser = UserModel(
        id: '',
        name: _nameController.text.trim(),
        username: _usernameController.text.trim().toLowerCase(),
        email: _emailController.text.trim(),
        mobile: _mobileController.text.trim(),
        role: _selectedRole,
        isActive: _isActive,
        isDeleted: false,
        passwordChanged: false,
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

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User created successfully!')),
        );
        Navigator.of(context).pop(true); // Return true to refresh list
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentUserProvider);

    return currentUserAsync.when(
      data: (currentUser) {
        if (currentUser == null) {
          return const AppEmptyState(
            icon: Icons.person_off_outlined,
            title: 'User not found',
          );
        }

        // Filter roles based on current user permissions
        // Customer and Farmer roles can only be created through their respective management sections
        final availableRoles = UserRole.values.where((role) {
          if (role == UserRole.superAdmin) {
            return currentUser.role.canManageUsers;
          }
          // Exclude customer role - it can only be created via Customer Management
          if (role == UserRole.customer) {
            return false;
          }
          // Exclude farmer role - it can only be created via Farmer Management
          if (role == UserRole.farmer) {
            return false;
          }
          return true;
        }).toList();

        return _UserDialogScaffold(
          icon: Icons.person_add_alt_1_outlined,
          title: 'Create New User',
          subtitle: 'Add a staff account and assign its role',
          onClose: () => Navigator.of(context).pop(),
          body: SingleChildScrollView(
            padding: EdgeInsets.all(context.isPhone ? AppSpacing.lg : AppSpacing.xl),
            child: Form(
              key: _formKey,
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
                    validator: (value) => value == null ? 'Role is required' : null,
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
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Name is required';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                      TextFormField(
                        controller: _usernameController,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.alternate_email, size: 20),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Username is required';
                          }
                          if (value.length < 5) {
                            return 'Username must be at least 5 characters';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined, size: 20),
                        ),
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Email is required';
                          }
                          if (!value.contains('@')) {
                            return 'Enter a valid email';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                      TextFormField(
                        controller: _mobileController,
                        decoration: const InputDecoration(
                          labelText: 'Mobile',
                          prefixIcon: Icon(Icons.phone_outlined, size: 20),
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Mobile is required';
                          }
                          return null;
                        },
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
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        obscureText: _obscurePassword,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Password is required';
                          }
                          if (value.length < 8) {
                            return 'Password must be at least 8 characters';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                      TextFormField(
                        controller: _confirmPasswordController,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          prefixIcon: const Icon(Icons.lock_outline, size: 20),
                          suffixIcon: IconButton(
                            tooltip: _obscureConfirmPassword ? 'Show password' : 'Hide password',
                            icon: Icon(
                              _obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                          ),
                        ),
                        obscureText: _obscureConfirmPassword,
                        validator: (value) {
                          if (value != _passwordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _activeSwitchFrame(
                    SwitchListTile(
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
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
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
            ),
          ],
        );
      },
      loading: () => const AppLoadingState(),
      error: (error, stack) => AppErrorState(message: 'Error: $error'),
    );
  }
}

class EditUserDialogContent extends ConsumerStatefulWidget {
  const EditUserDialogContent({super.key, required this.user});

  final UserModel user;

  @override
  ConsumerState<EditUserDialogContent> createState() => _EditUserDialogContentState();
}

class _EditUserDialogContentState extends ConsumerState<EditUserDialogContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;

  late bool _isActive;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _mobileController = TextEditingController(text: widget.user.mobile);
    _isActive = widget.user.isActive;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _handleUpdateUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userRepo = ref.read(userRepositoryProvider);
      final currentUser = await ref.read(currentUserProvider.future);

      if (currentUser == null) {
        throw Exception('Current user not found');
      }

      final updatedUser = widget.user.copyWith(
        name: _nameController.text.trim(),
        mobile: _mobileController.text.trim(),
        isActive: _isActive,
        updatedAt: DateTime.now(),
        updatedBy: currentUser.id,
      );

      await userRepo.updateUser(updatedUser, currentUser.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User updated successfully!')),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentUserProvider);

    return currentUserAsync.when(
      data: (currentUser) {
        if (currentUser == null) {
          return const AppEmptyState(
            icon: Icons.person_off_outlined,
            title: 'User not found',
          );
        }

        return _UserDialogScaffold(
          icon: Icons.edit_outlined,
          title: 'Edit User',
          subtitle: '@${widget.user.username}',
          onClose: () => Navigator.of(context).pop(),
          body: SingleChildScrollView(
            padding: EdgeInsets.all(context.isPhone ? AppSpacing.lg : AppSpacing.xl),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppFormSectionLabel('Account'),
                  AppFormGrid(
                    children: [
                      TextFormField(
                        initialValue: widget.user.username,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.alternate_email, size: 20),
                          helperText: 'Username cannot be changed',
                        ),
                        enabled: false,
                      ),
                      TextFormField(
                        initialValue: widget.user.email,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined, size: 20),
                          helperText: 'Email cannot be changed',
                        ),
                        enabled: false,
                      ),
                      TextFormField(
                        initialValue: widget.user.role.displayName,
                        decoration: const InputDecoration(
                          labelText: 'Role',
                          prefixIcon: Icon(Icons.badge_outlined, size: 20),
                          helperText: 'Role cannot be changed',
                        ),
                        enabled: false,
                      ),
                    ],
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
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Name is required';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                      TextFormField(
                        controller: _mobileController,
                        decoration: const InputDecoration(
                          labelText: 'Mobile',
                          prefixIcon: Icon(Icons.phone_outlined, size: 20),
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Mobile is required';
                          }
                          return null;
                        },
                        enabled: !_isLoading,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _activeSwitchFrame(
                    SwitchListTile(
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
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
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
            ),
          ],
        );
      },
      loading: () => const AppLoadingState(),
      error: (error, stack) => AppErrorState(message: 'Error: $error'),
    );
  }
}
