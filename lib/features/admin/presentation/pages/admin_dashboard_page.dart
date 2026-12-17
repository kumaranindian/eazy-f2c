import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/shared/logger/app_logger.dart';
import 'package:f2c/core/utils/image_url_helper.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/f2c_logo.dart';
import 'package:f2c/features/admin/models/apartment_model.dart';
import 'package:f2c/features/admin/models/branch_model.dart';
import 'package:f2c/features/admin/models/category_model.dart';
import 'package:f2c/features/admin/models/customer_model.dart';
import 'package:f2c/features/admin/models/farmer_model.dart';
import 'package:f2c/features/admin/models/hub_model.dart';
import 'package:f2c/features/admin/models/operational_schedule_model.dart';
import 'package:f2c/features/admin/models/product_model.dart';
import 'package:f2c/features/admin/presentation/pages/delivery/admin_delivery_page.dart';
import 'package:f2c/features/admin/presentation/pages/orders/admin_orders_page.dart';
import 'package:f2c/features/admin/presentation/pages/packaging/admin_packaging_page.dart';
import 'package:f2c/features/admin/presentation/pages/packaging/farmer_packaging_list_page.dart';
import 'package:f2c/features/admin/presentation/pages/profit_report_page.dart';
import 'package:f2c/features/admin/presentation/pages/reports/schedule_report_page.dart';
import 'package:f2c/features/admin/presentation/pages/settings/admin_settings_page.dart';
import 'package:f2c/features/admin/presentation/pages/transactions/admin_transactions_page.dart';
import 'package:f2c/features/admin/presentation/pages/users/users_list_page.dart';
import 'package:f2c/features/admin/presentation/widgets/add_apartment_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/add_branch_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/add_customer_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/add_farmer_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/add_hub_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/add_product_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/bulk_upload_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/coming_soon_banner.dart';
import 'package:f2c/features/admin/presentation/widgets/create_operational_schedule_wizard.dart';
import 'package:f2c/features/admin/presentation/widgets/delete_apartment_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/delete_branch_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/delete_customer_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/delete_farmer_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/delete_hub_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/delete_product_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_apartment_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_branch_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_customer_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_farmer_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_hub_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_product_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/update_operational_schedule_dialog.dart';
import 'package:f2c/features/admin/providers/apartment_providers.dart';
import 'package:f2c/features/admin/providers/branch_providers.dart';
import 'package:f2c/features/admin/providers/category_providers.dart';
import 'package:f2c/features/admin/providers/customer_providers.dart';
import 'package:f2c/features/admin/providers/farmer_providers.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/admin/providers/operational_schedule_providers.dart';
import 'package:f2c/features/admin/providers/product_providers.dart';
import 'package:f2c/features/authentication/models/user_role.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

enum DateFilterType {
  all,
  currentDay,
  currentWeek,
  thisMonth,
  custom,
}

class AdminDashboardPage extends ConsumerStatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  ConsumerState<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminNavItem {
  const _AdminNavItem(this.key, this.label, this.icon, this.selectedIcon);

  /// Must match the `_selectedMenu` keys used by `_buildDashboardContent`.
  final String key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _AdminNavSection {
  const _AdminNavSection(this.title, this.items);

  final String title;
  final List<_AdminNavItem> items;
}

const _superAdminNav = [
  _AdminNavSection('Administration', [
    _AdminNavItem('Users & Roles', 'Users & Roles', Icons.people_outline, Icons.people),
  ]),
];

const _adminNav = [
  _AdminNavSection('Overview', [
    _AdminNavItem('Dashboard', 'Dashboard', Icons.dashboard_outlined, Icons.dashboard),
    _AdminNavItem('Reports', 'Schedule Reports', Icons.assessment_outlined, Icons.assessment),
    _AdminNavItem('Profit Report', 'Profit Report', Icons.trending_up_outlined, Icons.trending_up),
  ]),
  _AdminNavSection('Operations', [
    _AdminNavItem('Operational Schedule', 'Schedules', Icons.calendar_month_outlined, Icons.calendar_month),
    _AdminNavItem('Orders', 'Orders', Icons.shopping_bag_outlined, Icons.shopping_bag),
    _AdminNavItem('Packaging', 'Packaging', Icons.inventory_outlined, Icons.inventory),
    _AdminNavItem('Farmer Packaging List', 'Farmer Packing List', Icons.checklist_outlined, Icons.checklist),
    _AdminNavItem('Deliveries', 'Deliveries', Icons.local_shipping_outlined, Icons.local_shipping),
  ]),
  _AdminNavSection('Catalog & Network', [
    _AdminNavItem('Product Management', 'Products', Icons.inventory_2_outlined, Icons.inventory_2),
    _AdminNavItem('Farmer Management', 'Farmers', Icons.agriculture_outlined, Icons.agriculture),
    _AdminNavItem('Customer Management', 'Customers', Icons.person_outline, Icons.person),
    _AdminNavItem('Branch Management', 'Branches', Icons.business_outlined, Icons.business),
    _AdminNavItem('HUB Management', 'Hubs', Icons.hub_outlined, Icons.hub),
    _AdminNavItem('Apartment Management', 'Apartments', Icons.apartment_outlined, Icons.apartment),
  ]),
  _AdminNavSection('Finance', [
    _AdminNavItem('Transactions', 'Transactions', Icons.receipt_long_outlined, Icons.receipt_long),
  ]),
  _AdminNavSection('System', [
    _AdminNavItem('Notifications', 'Notifications', Icons.notifications_outlined, Icons.notifications),
    _AdminNavItem('Users & Roles', 'Users & Roles', Icons.people_outline, Icons.people),
    _AdminNavItem('Settings', 'Settings', Icons.settings_outlined, Icons.settings),
  ]),
];

class _AdminDashboardPageState extends ConsumerState<AdminDashboardPage> {
  String _selectedMenu = 'Dashboard';

  /// User override for the sidebar collapse state on tablet/desktop. `null`
  /// means "use the default for this width" (collapsed on tablet only).
  bool? _collapsedOverride;

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 1200;
    final isTablet = size.width > 768 && size.width <= 1200;
    final isMobile = !isDesktop && !isTablet;
    final collapsed = _collapsedOverride ?? isTablet;
    final user = userAsync.valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      // Wrapped in a Builder so the top bar's menu button gets a context
      // that is actually a descendant of this Scaffold. Without this, the
      // captured `context` is this State's own context (the Scaffold's
      // parent, not a descendant), so `Scaffold.of(context).openDrawer()`
      // cannot find the Scaffold and the mobile hamburger menu never opens.
      body: Builder(
        builder: (scaffoldContext) => userAsync.when(
          data: (user) {
            if (user == null) {
              return const AppEmptyState(
                icon: Icons.person_off_outlined,
                title: 'User not found',
              );
            }

            // Set initial menu for super admin
            if (user.role.canManageUsers && _selectedMenu == 'Dashboard') {
              _selectedMenu = 'Users & Roles';
            }

            return Row(
              children: [
                if (!isMobile)
                  _buildSidebar(context, user, collapsed: collapsed),
                Expanded(
                  child: Column(
                    children: [
                      _buildTopBar(scaffoldContext, user, isDesktop, isMobile: isMobile, collapsed: collapsed),
                      Expanded(
                        child: _buildDashboardContent(context, isDesktop, isTablet),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
          loading: () => const AppLoadingState(message: 'Loading your workspace…'),
          error: (error, stack) => const AppErrorState(
            title: 'Unable to load your account',
            message: 'Please try again.',
          ),
        ),
      ),
      drawer: (isMobile && user != null) ? _buildDrawer(context, user) : null,
    );
  }

  List<_AdminNavSection> _navFor(user) {
    final isSuperAdmin = user.role == UserRole.superAdmin;
    // Super Admin sees only Users & Roles; regular Admin sees all menus.
    return isSuperAdmin ? _superAdminNav : _adminNav;
  }

  _AdminNavItem? _currentNavItem(user) {
    for (final section in _navFor(user)) {
      for (final item in section.items) {
        if (item.key == _selectedMenu) return item;
      }
    }
    return null;
  }

  Future<void> _logout(BuildContext context) async {
    try {
      final authRepo = ref.read(authRepositoryProvider);
      await authRepo.logout();
      ref.invalidate(currentSessionProvider);
      if (context.mounted) {
        context.go(RouteNames.login);
      }
    } catch (e) {
      AppLogger.error('Logout failed', e);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to log out. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Widget _buildSidebar(BuildContext context, user, {bool insideDrawer = false, bool collapsed = false}) {
    final sections = _navFor(user);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: collapsed ? 76 : 264,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: insideDrawer
            ? null
            : const Border(right: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            // Brand
            SizedBox(
              height: 64,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 20),
                child: Row(
                  mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: AppRadius.mdAll,
                      child: const F2CLogo(size: 34),
                    ),
                    if (!collapsed) ...[
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'F2C',
                              style: TextStyle(
                                fontSize: 18,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'Farm2Community',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: collapsed ? 12 : 12,
                  vertical: 12,
                ),
                children: [
                  for (final section in sections) ...[
                    if (collapsed)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                        child: Divider(),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                        child: Text(
                          section.title.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    for (final item in section.items)
                      _buildMenuItem(
                        item.icon,
                        item.key,
                        _selectedMenu == item.key,
                        insideDrawer: insideDrawer,
                        collapsed: collapsed,
                        label: item.label,
                        selectedIcon: item.selectedIcon,
                      ),
                  ],
                ],
              ),
            ),
            const Divider(),
            // Account + logout
            Padding(
              padding: const EdgeInsets.all(12),
              child: collapsed
                  ? Tooltip(
                      message: 'Logout',
                      child: IconButton(
                        onPressed: () => _logout(context),
                        icon: const Icon(Icons.logout_outlined, color: AppColors.error),
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          AppAvatar(name: user.name, size: 34),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  user.role.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Logout',
                            onPressed: () => _logout(context),
                            icon: const Icon(Icons.logout_outlined, size: 20, color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, user) {
    return Drawer(
      width: 288,
      child: _buildSidebar(context, user, insideDrawer: true),
    );
  }

  Widget _buildMenuItem(
    IconData icon,
    String title,
    bool isSelected, {
    int? badge,
    bool insideDrawer = false,
    bool collapsed = false,
    String? label,
    IconData? selectedIcon,
  }) {
    final text = label ?? title;
    final color = isSelected ? AppColors.primary : AppColors.textSecondary;

    void onTap() {
      setState(() {
        _selectedMenu = title;
      });
      _navigateToMenu(context, title);
      // Close the drawer after selection on mobile so the user isn't
      // left staring at the menu over the newly-selected content. Only
      // do this when rendered inside the Drawer — the permanent
      // desktop/tablet sidebar isn't a drawer and has no route to pop.
      if (insideDrawer) {
        Navigator.pop(context);
      }
    }

    final iconWidget = Icon(
      isSelected ? (selectedIcon ?? icon) : icon,
      color: isSelected ? AppColors.primary : AppColors.textTertiary,
      size: 20,
    );

    final tile = Material(
      color: isSelected ? AppColors.primarySoft.withValues(alpha: 0.7) : Colors.transparent,
      borderRadius: AppRadius.mdAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        hoverColor: AppColors.neutralSoft,
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
          child: collapsed
              ? Center(
                  child: badge != null
                      ? Badge(label: Text('$badge'), child: iconWidget)
                      : iconWidget,
                )
              : Row(
                  children: [
                    iconWidget,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: color,
                        ),
                      ),
                    ),
                    if (badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          badge.toString(),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: collapsed
          ? Tooltip(message: text, preferBelow: false, child: tile)
          : tile,
    );
  }

  void _navigateToMenu(BuildContext context, String menuTitle) {
    // All menu items are handled inline in the dashboard
    // No navigation needed - content changes based on _selectedMenu
  }

  Widget _buildTopBar(BuildContext context, user, bool isDesktop, {bool isMobile = false, bool collapsed = false}) {
    final navItem = _currentNavItem(user);
    final title = navItem?.label ?? _selectedMenu;

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: isMobile ? 'Open menu' : (collapsed ? 'Expand sidebar' : 'Collapse sidebar'),
            icon: Icon(
              isMobile
                  ? Icons.menu
                  : (collapsed ? Icons.menu_open : Icons.menu_open_outlined),
            ),
            onPressed: () {
              if (isMobile) {
                Scaffold.of(context).openDrawer();
              } else {
                setState(() => _collapsedOverride = !collapsed);
              }
            },
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 16 : 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (!isMobile)
                  Text(
                    'Welcome back, ${user.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
                  ),
              ],
            ),
          ),
          if (isDesktop) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textTertiary),
                  const SizedBox(width: 8),
                  Text(
                    DateFormat('EEE, dd MMM yyyy').format(DateTime.now()),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
          PopupMenuButton<String>(
            tooltip: 'Account',
            offset: const Offset(0, 52),
            onSelected: (value) {
              if (value == 'logout') _logout(context);
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                    ),
                    const SizedBox(height: 6),
                    AppStatusBadge(label: user.role.displayName, tone: AppTone.primary, dot: false),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_outlined, size: 18, color: AppColors.error),
                    SizedBox(width: 10),
                    Text('Logout', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppAvatar(name: user.name, size: 34),
                  if (!isMobile) ...[
                    const SizedBox(width: 8),
                    Text(
                      user.name.split(' ').first,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.keyboard_arrow_down, size: 18, color: AppColors.textTertiary),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardContent(BuildContext context, bool isDesktop, bool isTablet) {
    // Show Users & Roles content inline
    if (_selectedMenu == 'Users & Roles') {
      return _buildUsersAndRolesContent();
    }

    // Show Branch Management content inline
    if (_selectedMenu == 'Branch Management') {
      return _buildBranchManagementContent();
    }

    // Show HUB Management content inline
    if (_selectedMenu == 'HUB Management') {
      return _buildHubManagementContent();
    }

    // Show Apartment Management content inline
    if (_selectedMenu == 'Apartment Management') {
      return _buildApartmentManagementContent();
    }

    // Show Customer Management content inline
    if (_selectedMenu == 'Customer Management') {
      return _buildCustomerManagementContent();
    }

    // Show Farmer Management content inline
    if (_selectedMenu == 'Farmer Management') {
      return _buildFarmerManagementContent();
    }

    // Show Product Management content inline
    if (_selectedMenu == 'Product Management') {
      return _buildProductManagementContent();
    }

    // Show Operational Schedule content inline
    if (_selectedMenu == 'Operational Schedule') {
      return _buildOperationalScheduleContent();
    }

    // Show Orders page
    if (_selectedMenu == 'Orders') {
      return const AdminOrdersPage();
    }

    // Show Packaging page
    if (_selectedMenu == 'Packaging') {
      return const AdminPackagingPage();
    }

    // Show Farmer Packaging List page
    if (_selectedMenu == 'Farmer Packaging List') {
      return const FarmerPackagingListPage();
    }

    // Show Deliveries page
    if (_selectedMenu == 'Deliveries') {
      return const AdminDeliveryPage();
    }

    // Show Profit Report page
    if (_selectedMenu == 'Profit Report') {
      return const ProfitReportPage();
    }

    // Show Dashboard - Coming Soon
    if (_selectedMenu == 'Dashboard') {
      return const ComingSoonBanner(
        title: 'Dashboard Analytics',
        description: 'Comprehensive analytics dashboard with real-time insights, charts, and key performance indicators will be available soon.',
        icon: Icons.dashboard_outlined,
      );
    }

    // Show Reports: schedule-wise ordered vs packed vs delivered
    if (_selectedMenu == 'Reports') {
      return const ScheduleReportPage();
    }

    // Show Notifications - Coming Soon
    if (_selectedMenu == 'Notifications') {
      return const ComingSoonBanner(
        title: 'Notifications Center',
        description: 'Real-time notifications for orders, deliveries, system alerts, and important updates will be available soon.',
        icon: Icons.notifications_outlined,
      );
    }

    // Show Settings page
    if (_selectedMenu == 'Settings') {
      return const AdminSettingsPage();
    }

    // Show Transactions page
    if (_selectedMenu == 'Transactions') {
      return const AdminTransactionsPage();
    }

    // Default content (should not reach here)
    return AppPage(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1000;
          final gap = context.sectionGap;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStatsCards(isDesktop, isTablet),
              SizedBox(height: gap),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: _buildOrdersOverview(),
                    ),
                    SizedBox(width: gap),
                    Expanded(
                      child: _buildTopHubPerformance(),
                    ),
                  ],
                )
              else ...[
                _buildOrdersOverview(),
                SizedBox(height: gap),
                _buildTopHubPerformance(),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildUsersAndRolesContent() {
    // The users page header owns the "Add User" action (same
    // CreateUserDialogContent + usersListProvider refresh), so the shell no
    // longer floats its own Create User button over it.
    return const UsersListPage(embedded: true);
  }

  Widget _buildStatsCards(bool isDesktop, bool isTablet) {
    final stats = [
      {'title': 'Total Orders', 'value': '128', 'change': '+12% vs yesterday', 'icon': Icons.shopping_bag_outlined, 'color': Colors.blue},
      {'title': 'Pending Deliveries', 'value': '32', 'change': '+6% vs yesterday', 'icon': Icons.local_shipping_outlined, 'color': Colors.orange},
      {'title': 'Delivered Orders', 'value': '96', 'change': '+19% vs yesterday', 'icon': Icons.check_circle_outline, 'color': Colors.green},
      {'title': 'Total Revenue', 'value': '₹45,860', 'change': '+10% vs yesterday', 'icon': Icons.currency_rupee, 'color': Colors.purple},
    ];

    return AppStatGrid(
      minTileWidth: 220,
      children: stats.map(_buildDashboardStatCard).toList(),
    );
  }

  Widget _buildDashboardStatCard(Map<String, dynamic> stat) {
    return AppStatCard(
      label: stat['title'] as String,
      value: stat['value'] as String,
      caption: stat['change'] as String,
      icon: stat['icon'] as IconData,
      color: stat['color'] as Color,
    );
  }

  Widget _buildOrdersOverview() {
    return AppSectionCard(
      title: 'Orders Overview',
      icon: Icons.bar_chart_outlined,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: AppRadius.smAll,
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Last 7 Days', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            SizedBox(width: AppSpacing.xs),
            Icon(Icons.keyboard_arrow_down, size: 16, color: AppColors.textTertiary),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _buildLegend(AppColors.success, 'Placed'),
              _buildLegend(AppColors.warning, 'Packed'),
              _buildLegend(AppColors.info, 'Delivered'),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SizedBox(
            height: 160,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildBar('08 May', 40, 30, 20),
                _buildBar('09 May', 50, 35, 25),
                _buildBar('10 May', 60, 45, 30),
                _buildBar('11 May', 70, 50, 35),
                _buildBar('12 May', 80, 60, 40),
                _buildBar('13 May', 90, 70, 45),
                _buildBar('14 May', 100, 75, 50),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Divider(),
          const SizedBox(height: AppSpacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              final tiles = [
                _buildOrderStat('128', 'Placed\nTotal Orders', AppColors.info),
                _buildOrderStat('64', 'Packed\nTotal Orders', AppColors.warning),
                _buildOrderStat('96', 'Delivered\nTotal Orders', AppColors.success),
                _buildOrderStat('12', 'Canceled\nTotal Orders', AppColors.error),
              ];
              final columns = constraints.maxWidth < 420 ? 2 : 4;
              final width = constraints.maxWidth / columns;
              return Wrap(
                runSpacing: AppSpacing.lg,
                children: [for (final t in tiles) SizedBox(width: width, child: t)],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildBar(String label, double green, double orange, double blue) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Container(
            width: 16,
            height: green * 0.35,
            decoration: const BoxDecoration(
              color: AppColors.success,
              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
          Container(
            width: 16,
            height: orange * 0.35,
            color: AppColors.warning,
          ),
          Container(
            width: 16,
            height: blue * 0.35,
            decoration: const BoxDecoration(
              color: AppColors.info,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderStat(String value, String label, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _buildTopHubPerformance() {
    final hubs = [
      {'name': 'Polachery HUB', 'orders': 48, 'revenue': '₹16,650'},
      {'name': 'Velachery HUB', 'orders': 36, 'revenue': '₹12,240'},
      {'name': 'Tambaram HUB', 'orders': 28, 'revenue': '₹8,230'},
      {'name': 'Medavakkam HUB', 'orders': 16, 'revenue': '₹6,540'},
    ];

    const headerStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: AppColors.textTertiary,
    );

    return AppSectionCard(
      title: 'Top HUB Performance',
      icon: Icons.hub_outlined,
      trailing: TextButton(
        onPressed: () {},
        child: const Text('View All'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(child: Text('HUB NAME', style: headerStyle)),
              SizedBox(
                width: 64,
                child: Text('ORDERS', textAlign: TextAlign.center, style: headerStyle),
              ),
              SizedBox(
                width: 84,
                child: Text('REVENUE', textAlign: TextAlign.right, style: headerStyle),
              ),
            ],
          ),
          const Divider(height: AppSpacing.xl),
          ...hubs.map((hub) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        hub['name'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 64,
                      child: Center(
                        child: AppStatusBadge(
                          label: hub['orders'].toString(),
                          tone: AppTone.purple,
                          dot: false,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 84,
                      child: Text(
                        hub['revenue'] as String,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Performance based on delivered orders',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  /// Shared frame for the Branch / HUB / Apartment / Customer / Farmer tabs:
  /// header, KPI grid, then a table (wide) or cards (narrow).
  Widget _buildEntityManagementTab<T>({
    required String title,
    required String subtitle,
    required Widget primaryAction,
    required AsyncValue<Map<String, int>> statsAsync,
    required List<Widget> Function(Map<String, int> stats) statCards,
    required AsyncValue<List<T>> itemsAsync,
    required String listLabel,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptyMessage,
    required String errorLabel,
    required List<AppTableColumn<T>> columns,
  }) {
    final header = AppPageHeader(
      title: title,
      subtitle: subtitle,
      breadcrumbs: ['Dashboard', title],
      actions: [primaryAction],
    );

    final stats = statsAsync.when(
      data: (stats) => AppStatGrid(
        minTileWidth: 180,
        children: statCards(stats),
      ),
      loading: () => const SizedBox(height: 112, child: AppLoadingState()),
      error: (error, stack) => _InlineError(message: 'Error loading stats: $error'),
    );

    return itemsAsync.when(
      data: (items) {
        if (items.isEmpty) {
          return _AdminTabLayout<T>(
            header: header,
            sections: [stats],
            placeholder: AppSurface(
              child: AppEmptyState(
                icon: emptyIcon,
                title: emptyTitle,
                message: emptyMessage,
              ),
            ),
          );
        }

        return _AdminTabLayout<T>(
          header: header,
          sections: [stats],
          listTitle: listLabel,
          listCount: items.length,
          items: items,
          columns: columns,
        );
      },
      loading: () => _AdminTabLayout<T>(
        header: header,
        sections: [stats],
        placeholder: const AppLoadingState(),
      ),
      error: (error, stack) => _AdminTabLayout<T>(
        header: header,
        sections: [stats],
        placeholder: AppSurface(
          child: AppErrorState(
            title: 'Error loading $errorLabel',
            message: '$error',
          ),
        ),
      ),
    );
  }

  Widget _buildBranchManagementContent() {
    final statsAsync = ref.watch(branchStatsProvider);
    final branchesAsync = ref.watch(branchesStreamProvider);

    return _buildEntityManagementTab<BranchModel>(
      title: 'Branch Management',
      subtitle: 'Branch locations, managers and the HUBs they serve.',
      primaryAction: ElevatedButton.icon(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddBranchDialog(),
          );
        },
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add Branch'),
      ),
      statsAsync: statsAsync,
      statCards: (stats) => [
        _buildStatCard(
          'Total Branches',
          stats['totalBranches'].toString(),
          'All Locations',
          Icons.business_outlined,
          Colors.blue,
        ),
        _buildStatCard(
          'Active Branches',
          stats['activeBranches'].toString(),
          'Currently Active',
          Icons.check_circle_outline,
          Colors.green,
        ),
        _buildStatCard(
          'Inactive Branches',
          stats['inactiveBranches'].toString(),
          'Not Active',
          Icons.cancel_outlined,
          Colors.red,
        ),
        _buildStatCard(
          'Deleted Branches',
          stats['deletedBranches'].toString(),
          'Soft Deleted',
          Icons.delete_outline,
          Colors.grey,
        ),
        _buildStatCard(
          'Total HUBs',
          stats['totalHubs'].toString(),
          'Across All Branches',
          Icons.hub_outlined,
          Colors.purple,
        ),
      ],
      itemsAsync: branchesAsync,
      listLabel: 'Branches',
      emptyIcon: Icons.business_outlined,
      emptyTitle: 'No Branches Yet',
      emptyMessage: 'Click "Add Branch" to create your first branch',
      errorLabel: 'branches',
      columns: [
        AppTableColumn<BranchModel>(
          label: 'Branch',
          flex: 3,
          cellBuilder: (context, branch) => _EntityNameCell(
            name: branch.name,
            caption: branch.code,
            icon: Icons.business_outlined,
            isDeleted: branch.isDeleted,
            isActive: branch.isActive,
          ),
        ),
        AppTableColumn<BranchModel>(
          label: 'Location',
          flex: 2,
          cellBuilder: (context, branch) => _CellText(branch.location, muted: branch.isDeleted),
        ),
        AppTableColumn<BranchModel>(
          label: 'Manager',
          flex: 2,
          cellBuilder: (context, branch) => _CellText(
            branch.manager,
            secondary: branch.phone,
            muted: branch.isDeleted,
          ),
        ),
        AppTableColumn<BranchModel>(
          label: 'Status',
          width: 112,
          cellBuilder: (context, branch) => _EntityStatusBadge(
            isDeleted: branch.isDeleted,
            isActive: branch.isActive,
          ),
        ),
        AppTableColumn<BranchModel>(
          label: 'Actions',
          width: _kActionsColumnWidth,
          isActions: true,
          alignment: Alignment.centerRight,
          cellBuilder: (context, branch) {
            final isDeleted = branch.isDeleted;
            if (isDeleted) {
              return _RestoreButton(
                onPressed: () async {
                  try {
                    final user = ref.read(currentUserProvider).value;
                    if (user == null) return;

                    final repository = ref.read(branchRepositoryProvider);
                    await repository.restoreBranch(
                      branch.id,
                      user.id,
                      user.role,
                    );

                    // Refresh stats to update metrics
                    ref.invalidate(branchStatsProvider);

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Branch restored successfully'),
                          backgroundColor: Colors.green,
                        ),
                      );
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
                },
              );
            }
            return _EditDeleteActions(
              onEdit: () {
                showDialog(
                  context: context,
                  builder: (context) => EditBranchDialog(
                    branch: branch,
                  ),
                );
              },
              onDelete: () {
                showDialog(
                  context: context,
                  builder: (context) => DeleteBranchDialog(
                    branch: branch,
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, String subtitle, IconData icon, Color color) {
    return AppStatCard(
      label: title,
      value: value,
      caption: subtitle,
      icon: icon,
      color: color,
    );
  }

  Widget _buildHubManagementContent() {
    final statsAsync = ref.watch(hubStatsProvider);
    final hubsAsync = ref.watch(hubsStreamProvider);

    return _buildEntityManagementTab<HubModel>(
      title: 'HUB Management',
      subtitle: 'Distribution HUBs and the apartments they deliver to.',
      primaryAction: ElevatedButton.icon(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddHubDialog(),
          );
        },
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add HUB'),
      ),
      statsAsync: statsAsync,
      statCards: (stats) => [
        _buildStatCard(
          'Total HUBs',
          stats['totalHubs'].toString(),
          'All Locations',
          Icons.hub_outlined,
          Colors.blue,
        ),
        _buildStatCard(
          'Active HUBs',
          stats['activeHubs'].toString(),
          'Currently Active',
          Icons.check_circle_outline,
          Colors.green,
        ),
        _buildStatCard(
          'Inactive HUBs',
          stats['inactiveHubs'].toString(),
          'Not Active',
          Icons.cancel_outlined,
          Colors.red,
        ),
        _buildStatCard(
          'Deleted HUBs',
          stats['deletedHubs'].toString(),
          'Soft Deleted',
          Icons.delete_outline,
          Colors.grey,
        ),
        _buildStatCard(
          'Total Branches',
          stats['totalBranches'].toString(),
          'Across All HUBs',
          Icons.business_outlined,
          Colors.purple,
        ),
      ],
      itemsAsync: hubsAsync,
      listLabel: 'HUBs',
      emptyIcon: Icons.hub_outlined,
      emptyTitle: 'No HUBs Yet',
      emptyMessage: 'Click "Add HUB" to create your first HUB',
      errorLabel: 'HUBs',
      columns: [
        AppTableColumn<HubModel>(
          label: 'HUB',
          flex: 3,
          cellBuilder: (context, hub) => _EntityNameCell(
            name: hub.name,
            icon: Icons.hub_outlined,
            isDeleted: hub.isDeleted,
            isActive: hub.isActive,
          ),
        ),
        AppTableColumn<HubModel>(
          label: 'Branch',
          flex: 2,
          cellBuilder: (context, hub) => _CellText(hub.branchName, muted: hub.isDeleted),
        ),
        AppTableColumn<HubModel>(
          label: 'Apartments',
          flex: 1,
          cellBuilder: (context, hub) => _CellText('${hub.apartmentCount}', muted: hub.isDeleted),
        ),
        AppTableColumn<HubModel>(
          label: 'Status',
          width: 112,
          cellBuilder: (context, hub) => _EntityStatusBadge(
            isDeleted: hub.isDeleted,
            isActive: hub.isActive,
          ),
        ),
        AppTableColumn<HubModel>(
          label: 'Actions',
          width: _kActionsColumnWidth,
          isActions: true,
          alignment: Alignment.centerRight,
          cellBuilder: (context, hub) {
            final isDeleted = hub.isDeleted;
            if (isDeleted) {
              return _RestoreButton(
                onPressed: () async {
                  try {
                    final user = ref.read(currentUserProvider).value;
                    if (user == null) return;

                    final repository = ref.read(hubRepositoryProvider);
                    await repository.restoreHub(
                      hub.id,
                      user.id,
                      user.role,
                    );

                    ref.invalidate(hubStatsProvider);

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('HUB restored successfully'),
                          backgroundColor: Colors.green,
                        ),
                      );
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
                },
              );
            }
            return _EditDeleteActions(
              onEdit: () {
                showDialog(
                  context: context,
                  builder: (context) => EditHubDialog(
                    hub: hub,
                  ),
                );
              },
              onDelete: () {
                showDialog(
                  context: context,
                  builder: (context) => DeleteHubDialog(
                    hub: hub,
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildApartmentManagementContent() {
    final statsAsync = ref.watch(apartmentStatsProvider);
    final apartmentsAsync = ref.watch(apartmentsStreamProvider);

    return _buildEntityManagementTab<ApartmentModel>(
      title: 'Apartment Management',
      subtitle: 'Apartment communities, delivery slots and customer counts.',
      primaryAction: ElevatedButton.icon(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddApartmentDialog(),
          );
        },
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add Apartment'),
      ),
      statsAsync: statsAsync,
      statCards: (stats) => [
        _buildStatCard(
          'Total Apartments',
          stats['totalApartments'].toString(),
          'All Locations',
          Icons.apartment_outlined,
          Colors.blue,
        ),
        _buildStatCard(
          'Active Apartments',
          stats['activeApartments'].toString(),
          'Currently Active',
          Icons.check_circle_outline,
          Colors.green,
        ),
        _buildStatCard(
          'Inactive Apartments',
          stats['inactiveApartments'].toString(),
          'Not Active',
          Icons.cancel_outlined,
          Colors.red,
        ),
        _buildStatCard(
          'Deleted Apartments',
          stats['deletedApartments'].toString(),
          'Soft Deleted',
          Icons.delete_outline,
          Colors.grey,
        ),
        _buildStatCard(
          'Total HUBs',
          stats['totalHubs'].toString(),
          'Across All Apartments',
          Icons.hub_outlined,
          Colors.purple,
        ),
      ],
      itemsAsync: apartmentsAsync,
      listLabel: 'Apartments',
      emptyIcon: Icons.apartment_outlined,
      emptyTitle: 'No Apartments Yet',
      emptyMessage: 'Click "Add Apartment" to create your first apartment',
      errorLabel: 'apartments',
      columns: [
        AppTableColumn<ApartmentModel>(
          label: 'Apartment',
          flex: 3,
          cellBuilder: (context, apartment) => _EntityNameCell(
            name: apartment.name,
            caption: apartment.location,
            icon: Icons.apartment_outlined,
            isDeleted: apartment.isDeleted,
            isActive: apartment.isActive,
          ),
        ),
        AppTableColumn<ApartmentModel>(
          label: 'HUB',
          flex: 2,
          cellBuilder: (context, apartment) => _CellText(apartment.hubName, muted: apartment.isDeleted),
        ),
        AppTableColumn<ApartmentModel>(
          label: 'Delivery',
          flex: 2,
          cellBuilder: (context, apartment) => _CellText(
            '${apartment.deliveryDay} @ ${apartment.deliveryTime}',
            muted: apartment.isDeleted,
          ),
        ),
        AppTableColumn<ApartmentModel>(
          label: 'Customers',
          flex: 1,
          cellBuilder: (context, apartment) => _CellText('${apartment.totalCustomers}', muted: apartment.isDeleted),
        ),
        AppTableColumn<ApartmentModel>(
          label: 'Status',
          width: 112,
          cellBuilder: (context, apartment) => _EntityStatusBadge(
            isDeleted: apartment.isDeleted,
            isActive: apartment.isActive,
          ),
        ),
        AppTableColumn<ApartmentModel>(
          label: 'Actions',
          width: _kActionsColumnWidth,
          isActions: true,
          alignment: Alignment.centerRight,
          cellBuilder: (context, apartment) {
            final isDeleted = apartment.isDeleted;
            if (isDeleted) {
              return _RestoreButton(
                onPressed: () async {
                  try {
                    final user = ref.read(currentUserProvider).value;
                    if (user == null) return;

                    final repository = ref.read(apartmentRepositoryProvider);
                    await repository.restoreApartment(
                      apartment.id,
                      user.id,
                      user.role,
                    );

                    ref.invalidate(apartmentStatsProvider);

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Apartment restored successfully'),
                          backgroundColor: Colors.green,
                        ),
                      );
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
                },
              );
            }
            return _EditDeleteActions(
              onEdit: () {
                showDialog(
                  context: context,
                  builder: (context) => EditApartmentDialog(
                    apartment: apartment,
                  ),
                );
              },
              onDelete: () {
                showDialog(
                  context: context,
                  builder: (context) => DeleteApartmentDialog(
                    apartment: apartment,
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildCustomerManagementContent() {
    final statsAsync = ref.watch(customerStatsProvider);
    final customersAsync = ref.watch(customersStreamProvider);

    return _buildEntityManagementTab<CustomerModel>(
      title: 'Customer Management',
      subtitle: 'Registered customers, their apartments and order history.',
      primaryAction: ElevatedButton.icon(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddCustomerDialog(),
          );
        },
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add Customer'),
      ),
      statsAsync: statsAsync,
      statCards: (stats) => [
        _buildStatCard(
          'Total Customers',
          stats['totalCustomers'].toString(),
          'All Locations',
          Icons.people_outline,
          Colors.blue,
        ),
        _buildStatCard(
          'Active Customers',
          stats['activeCustomers'].toString(),
          'Currently Active',
          Icons.check_circle_outline,
          Colors.green,
        ),
        _buildStatCard(
          'Inactive Customers',
          stats['inactiveCustomers'].toString(),
          'Not Active',
          Icons.cancel_outlined,
          Colors.red,
        ),
        _buildStatCard(
          'Deleted Customers',
          stats['deletedCustomers'].toString(),
          'Soft Deleted',
          Icons.delete_outline,
          Colors.grey,
        ),
        _buildStatCard(
          'Total Orders',
          stats['totalOrders'].toString(),
          'All Time',
          Icons.shopping_cart_outlined,
          Colors.purple,
        ),
      ],
      itemsAsync: customersAsync,
      listLabel: 'Customers',
      emptyIcon: Icons.people_outline,
      emptyTitle: 'No Customers Yet',
      emptyMessage: 'Click "Add Customer" to create your first customer',
      errorLabel: 'customers',
      columns: [
        AppTableColumn<CustomerModel>(
          label: 'Customer',
          flex: 3,
          cellBuilder: (context, customer) => _EntityNameCell(
            name: customer.name,
            caption: customer.phone,
            icon: Icons.person_outline,
            isDeleted: customer.isDeleted,
            isActive: customer.isActive,
          ),
        ),
        AppTableColumn<CustomerModel>(
          label: 'Email',
          flex: 3,
          cellBuilder: (context, customer) => _CellText(customer.email, muted: customer.isDeleted),
        ),
        AppTableColumn<CustomerModel>(
          label: 'Apartment',
          flex: 3,
          cellBuilder: (context, customer) => _CellText(
            customer.apartmentName,
            secondary: customer.address,
            muted: customer.isDeleted,
          ),
        ),
        AppTableColumn<CustomerModel>(
          label: 'Orders',
          flex: 1,
          cellBuilder: (context, customer) => _CellText('${customer.totalOrders}', muted: customer.isDeleted),
        ),
        AppTableColumn<CustomerModel>(
          label: 'Status',
          width: 112,
          cellBuilder: (context, customer) => _EntityStatusBadge(
            isDeleted: customer.isDeleted,
            isActive: customer.isActive,
          ),
        ),
        AppTableColumn<CustomerModel>(
          label: 'Actions',
          width: _kActionsColumnWidth,
          isActions: true,
          alignment: Alignment.centerRight,
          cellBuilder: (context, customer) {
            final isDeleted = customer.isDeleted;
            if (isDeleted) {
              return _RestoreButton(
                onPressed: () async {
                  try {
                    final user = ref.read(currentUserProvider).value;
                    if (user == null) return;

                    final repository = ref.read(customerRepositoryProvider);
                    await repository.restoreCustomer(
                      customer.id,
                      user.id,
                      user.role,
                    );

                    ref.invalidate(customerStatsProvider);

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Customer restored successfully'),
                          backgroundColor: Colors.green,
                        ),
                      );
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
                },
              );
            }
            return _EditDeleteActions(
              onEdit: () {
                showDialog(
                  context: context,
                  builder: (context) => EditCustomerDialog(
                    customer: customer,
                  ),
                );
              },
              onDelete: () {
                showDialog(
                  context: context,
                  builder: (context) => DeleteCustomerDialog(
                    customer: customer,
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildFarmerManagementContent() {
    final statsAsync = ref.watch(farmerStatsProvider);
    final farmersAsync = ref.watch(farmersStreamProvider);

    return _buildEntityManagementTab<FarmerModel>(
      title: 'Farmer Management',
      subtitle: 'Partner farmers, their contact details and deliveries.',
      primaryAction: ElevatedButton.icon(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddFarmerDialog(),
          );
        },
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add Farmer'),
      ),
      statsAsync: statsAsync,
      statCards: (stats) => [
        _buildStatCard(
          'Total Farmers',
          stats['totalFarmers'].toString(),
          'All Locations',
          Icons.agriculture,
          Colors.green,
        ),
        _buildStatCard(
          'Active Farmers',
          stats['activeFarmers'].toString(),
          'Currently Active',
          Icons.check_circle_outline,
          Colors.green,
        ),
        _buildStatCard(
          'Inactive Farmers',
          stats['inactiveFarmers'].toString(),
          'Not Active',
          Icons.cancel_outlined,
          Colors.red,
        ),
        _buildStatCard(
          'Deleted Farmers',
          stats['deletedFarmers'].toString(),
          'Soft Deleted',
          Icons.delete_outline,
          Colors.grey,
        ),
        _buildStatCard(
          'Total Deliveries',
          stats['totalDeliveries'].toString(),
          'All Time',
          Icons.local_shipping_outlined,
          Colors.purple,
        ),
      ],
      itemsAsync: farmersAsync,
      listLabel: 'Farmers',
      emptyIcon: Icons.agriculture,
      emptyTitle: 'No Farmers Yet',
      emptyMessage: 'Click "Add Farmer" to create your first farmer',
      errorLabel: 'farmers',
      columns: [
        AppTableColumn<FarmerModel>(
          label: 'Farmer',
          flex: 3,
          cellBuilder: (context, farmer) => _EntityNameCell(
            name: farmer.name,
            caption: farmer.phone,
            icon: Icons.agriculture_outlined,
            isDeleted: farmer.isDeleted,
            isActive: farmer.isActive,
          ),
        ),
        AppTableColumn<FarmerModel>(
          label: 'Email',
          flex: 3,
          cellBuilder: (context, farmer) => _CellText(farmer.email, muted: farmer.isDeleted),
        ),
        AppTableColumn<FarmerModel>(
          label: 'Location',
          flex: 2,
          cellBuilder: (context, farmer) => _CellText(farmer.location, muted: farmer.isDeleted),
        ),
        AppTableColumn<FarmerModel>(
          label: 'Deliveries',
          flex: 1,
          cellBuilder: (context, farmer) => _CellText('${farmer.totalDeliveries}', muted: farmer.isDeleted),
        ),
        AppTableColumn<FarmerModel>(
          label: 'Status',
          width: 112,
          cellBuilder: (context, farmer) => _EntityStatusBadge(
            isDeleted: farmer.isDeleted,
            isActive: farmer.isActive,
          ),
        ),
        AppTableColumn<FarmerModel>(
          label: 'Actions',
          width: _kActionsColumnWidth,
          isActions: true,
          alignment: Alignment.centerRight,
          cellBuilder: (context, farmer) {
            final isDeleted = farmer.isDeleted;
            if (isDeleted) {
              return _RestoreButton(
                onPressed: () async {
                  try {
                    final user = ref.read(currentUserProvider).value;
                    if (user == null) return;

                    final repository = ref.read(farmerRepositoryProvider);
                    await repository.restoreFarmer(
                      farmer.id,
                      user.id,
                      user.role,
                    );

                    ref.invalidate(farmerStatsProvider);

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Farmer restored successfully'),
                          backgroundColor: Colors.green,
                        ),
                      );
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
                },
              );
            }
            return _EditDeleteActions(
              onEdit: () {
                showDialog(
                  context: context,
                  builder: (context) => EditFarmerDialog(
                    farmer: farmer,
                  ),
                );
              },
              onDelete: () {
                showDialog(
                  context: context,
                  builder: (context) => DeleteFarmerDialog(
                    farmer: farmer,
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildProductManagementContent() {
    return const _ProductManagementContent();
  }

  Widget _buildOperationalScheduleContent() {
    return const _OperationalScheduleContent();
  }
}

class _OperationalScheduleContent extends ConsumerStatefulWidget {
  const _OperationalScheduleContent();

  @override
  ConsumerState<_OperationalScheduleContent> createState() => _OperationalScheduleContentState();
}

class _OperationalScheduleContentState extends ConsumerState<_OperationalScheduleContent> {
  String? _selectedStatusFilter;
  DateFilterType _dateFilterType = DateFilterType.all;
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  DateTimeRange _getDateRange() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    switch (_dateFilterType) {
      case DateFilterType.all:
        // Return a very wide range to include all schedules (past 10 years to future 10 years)
        return DateTimeRange(
          start: DateTime(now.year - 10, 1, 1),
          end: DateTime(now.year + 10, 12, 31),
        );
      case DateFilterType.currentDay:
        return DateTimeRange(start: today, end: today.add(const Duration(days: 1)));
      case DateFilterType.currentWeek:
        final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
        final endOfWeek = startOfWeek.add(const Duration(days: 7));
        return DateTimeRange(start: startOfWeek, end: endOfWeek);
      case DateFilterType.thisMonth:
        final startOfMonth = DateTime(now.year, now.month, 1);
        final endOfMonth = DateTime(now.year, now.month + 1, 1);
        return DateTimeRange(start: startOfMonth, end: endOfMonth);
      case DateFilterType.custom:
        if (_customStartDate != null && _customEndDate != null) {
          return DateTimeRange(
            start: DateTime(_customStartDate!.year, _customStartDate!.month, _customStartDate!.day),
            end: DateTime(_customEndDate!.year, _customEndDate!.month, _customEndDate!.day).add(const Duration(days: 1)),
          );
        }
        return DateTimeRange(start: today, end: today.add(const Duration(days: 1)));
    }
  }

  Widget _buildTodayStatCard(String totalValue, String activeValue, String inactiveValue, IconData icon, Color color) {
    return AppStatCard(
      label: 'Today',
      value: totalValue,
      icon: icon,
      color: color,
      footer: Row(
        children: [
          Expanded(child: _buildTodaySplit(activeValue, 'Active', AppTone.success)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _buildTodaySplit(inactiveValue, 'Inactive', AppTone.neutral)),
        ],
      ),
    );
  }

  Widget _buildTodaySplit(String value, String label, AppTone tone) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.sm),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: AppRadius.smAll,
      ),
      child: Row(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tone.foreground,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleFilters(BuildContext context) {
    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 600;
          final fieldWidth = narrow ? constraints.maxWidth : 240.0;
          final dateWidth = narrow ? (constraints.maxWidth - AppSpacing.md) / 2 : 170.0;

          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: fieldWidth,
                child: DropdownButtonFormField<String>(
                  value: _selectedStatusFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Filter by Status',
                    hintText: 'All Statuses',
                    prefixIcon: Icon(Icons.filter_list, size: 20),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Statuses')),
                    DropdownMenuItem(value: 'active', child: Text('Active')),
                    DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedStatusFilter = value;
                    });
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth,
                child: DropdownButtonFormField<DateFilterType>(
                  value: _dateFilterType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Date Filter',
                    prefixIcon: Icon(Icons.date_range_outlined, size: 20),
                  ),
                  items: const [
                    DropdownMenuItem(value: DateFilterType.all, child: Text('All Schedules')),
                    DropdownMenuItem(value: DateFilterType.currentDay, child: Text('Current Day')),
                    DropdownMenuItem(value: DateFilterType.currentWeek, child: Text('Current Week')),
                    DropdownMenuItem(value: DateFilterType.thisMonth, child: Text('This Month')),
                    DropdownMenuItem(value: DateFilterType.custom, child: Text('Custom Range')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _dateFilterType = value!;
                      if (value != DateFilterType.custom) {
                        _customStartDate = null;
                        _customEndDate = null;
                      }
                    });
                  },
                ),
              ),
              if (_dateFilterType == DateFilterType.custom) ...[
                SizedBox(
                  width: dateWidth,
                  child: InkWell(
                    borderRadius: AppRadius.mdAll,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _customStartDate ?? DateTime.now(),
                        firstDate: DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _customStartDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(
                        _customStartDate != null
                            ? '${_customStartDate!.day}/${_customStartDate!.month}/${_customStartDate!.year}'
                            : 'From',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: _customStartDate != null ? AppColors.textPrimary : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: dateWidth,
                  child: InkWell(
                    borderRadius: AppRadius.mdAll,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _customEndDate ?? DateTime.now(),
                        firstDate: _customStartDate ?? DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _customEndDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(
                        _customEndDate != null
                            ? '${_customEndDate!.day}/${_customEndDate!.month}/${_customEndDate!.year}'
                            : 'To',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: _customEndDate != null ? AppColors.textPrimary : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedStatusFilter = null;
                    _dateFilterType = DateFilterType.all;
                    _customStartDate = null;
                    _customEndDate = null;
                  });
                },
                icon: const Icon(Icons.clear, size: 18),
                label: const Text('Clear Filters'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedulesAsync = ref.watch(schedulesStreamProvider);
    final statsAsync = ref.watch(scheduleStatsProvider);
    final gap = context.sectionGap;

    return AppPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          AppPageHeader(
            title: 'Operational Schedule',
            subtitle: 'Plan when products are open for ordering at each branch and HUB.',
            breadcrumbs: const ['Dashboard', 'Operational Schedule'],
            actions: [
              ElevatedButton.icon(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => const CreateOperationalScheduleWizard(),
                  );
                },
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Create Schedule'),
              ),
            ],
          ),
          SizedBox(height: gap),

          // Stats Cards
          statsAsync.when(
            data: (stats) => AppStatGrid(
              minTileWidth: 200,
              children: [
                _buildStatCard(
                  'Total Schedules',
                  stats['totalSchedules'].toString(),
                  'All Time',
                  Icons.schedule,
                  Colors.blue,
                ),
                _buildStatCard(
                  'Active',
                  stats['activeSchedules'].toString(),
                  'Pending & In Progress',
                  Icons.play_circle_outline,
                  Colors.green,
                ),
                _buildStatCard(
                  'Inactive',
                  stats['inactiveSchedules'].toString(),
                  'Completed & Cancelled',
                  Icons.pause_circle_outline,
                  Colors.grey,
                ),
                _buildTodayStatCard(
                  stats['todaySchedules'].toString(),
                  stats['todayActiveSchedules'].toString(),
                  stats['todayInactiveSchedules'].toString(),
                  Icons.today,
                  Colors.purple,
                ),
              ],
            ),
            loading: () => const SizedBox(height: 112, child: AppLoadingState()),
            error: (error, stack) => _InlineError(message: 'Error loading stats: $error'),
          ),
          SizedBox(height: gap),

          // Filters
          _buildScheduleFilters(context),
          SizedBox(height: gap),

          // Schedule List
          schedulesAsync.when(
              data: (schedules) {
                print('DEBUG: Total schedules fetched: ${schedules.length}');
                print('DEBUG: Selected status filter: $_selectedStatusFilter');
                print('DEBUG: Selected date filter type: $_dateFilterType');

                // Apply filters
                List<OperationalScheduleModel> filteredSchedules = schedules
                    .where((s) => !s.isDeleted)
                    .toList();

                print('DEBUG: After deleted filter: ${filteredSchedules.length}');

                if (_selectedStatusFilter != null) {
                  if (_selectedStatusFilter == 'active') {
                    // Active: pending or inProgress
                    filteredSchedules = filteredSchedules
                        .where((s) => s.status == ScheduleStatus.pending || s.status == ScheduleStatus.inProgress)
                        .toList();
                  } else if (_selectedStatusFilter == 'inactive') {
                    // Inactive: completed or cancelled
                    filteredSchedules = filteredSchedules
                        .where((s) => s.status == ScheduleStatus.completed || s.status == ScheduleStatus.cancelled)
                        .toList();
                  } else {
                    // Specific status filter
                    filteredSchedules = filteredSchedules
                        .where((s) => s.status.toString().split('.').last == _selectedStatusFilter)
                        .toList();
                  }
                  print('DEBUG: After status filter: ${filteredSchedules.length}');
                }

                // Apply date filter based on selected type
                final dateRange = _getDateRange();
                print('DEBUG: Date range - Start: ${dateRange.start}, End: ${dateRange.end}');
                
                filteredSchedules = filteredSchedules
                    .where((s) {
                      final scheduleDate = DateTime(
                        s.scheduledDate.year,
                        s.scheduledDate.month,
                        s.scheduledDate.day,
                      );
                      
                      print('DEBUG: Schedule - Type: ${s.recurrenceType}, Date: $scheduleDate, Branch: ${s.branchName}');
                      
                      // For recurring schedules (daily/weekly), check if the recurrence period overlaps with the date range
                      if (s.recurrenceType != ScheduleRecurrenceType.oneTime) {
                        final recurrenceEndDate = s.recurrenceEndDate != null
                            ? DateTime(s.recurrenceEndDate!.year, s.recurrenceEndDate!.month, s.recurrenceEndDate!.day)
                            : null;
                        
                        final passes = scheduleDate.isBefore(dateRange.end) &&
                            (recurrenceEndDate == null || recurrenceEndDate.isAfter(dateRange.start) || recurrenceEndDate.isAtSameMomentAs(dateRange.start));
                        print('DEBUG: Recurring schedule passes filter: $passes');
                        return passes;
                      }
                      
                      // For one-time schedules, check if the date is within the range
                      final passes = (scheduleDate.isAtSameMomentAs(dateRange.start) || scheduleDate.isAfter(dateRange.start)) &&
                          scheduleDate.isBefore(dateRange.end);
                      print('DEBUG: One-time schedule passes filter: $passes');
                      return passes;
                    })
                    .toList();
                print('DEBUG: After date filter: ${filteredSchedules.length}');

                // Calculate pagination
                final totalPages = (filteredSchedules.length / _itemsPerPage).ceil();
                final startIndex = (_currentPage - 1) * _itemsPerPage;
                final endIndex = startIndex + _itemsPerPage;
                final paginatedSchedules = filteredSchedules.skip(startIndex).take(_itemsPerPage).toList();

                print('DEBUG: Final filtered count: ${filteredSchedules.length}');
                print('DEBUG: Total pages: $totalPages, Current page: $_currentPage');

                if (filteredSchedules.isEmpty) {
                  return const AppSurface(
                    child: AppEmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'No Schedules Found',
                      message: 'Try adjusting your filters or create a new schedule',
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ListHeading(
                      title: 'Schedules',
                      count: filteredSchedules.length,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final narrow = constraints.maxWidth < _kTabCardBreakpoint;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var index = 0; index < paginatedSchedules.length; index++) ...[
                              if (index > 0) const SizedBox(height: AppSpacing.md),
                              _buildScheduleTile(paginatedSchedules[index], narrow),
                            ],
                          ],
                        );
                      },
                    ),
                    if (totalPages > 1) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Previous page',
                            icon: const Icon(Icons.chevron_left),
                            onPressed: _currentPage > 1
                                ? () => setState(() => _currentPage--)
                                : null,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            'Page $_currentPage of $totalPages',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          IconButton(
                            tooltip: 'Next page',
                            icon: const Icon(Icons.chevron_right),
                            onPressed: _currentPage < totalPages
                                ? () => setState(() => _currentPage++)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
              loading: () => const AppLoadingState(),
              error: (error, stack) => AppSurface(
                child: AppErrorState(
                  title: 'Error loading schedules',
                  message: '$error',
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// One expandable schedule card. On wide layouts the status and actions
  /// sit on the right; on narrow layouts they move under the details so the
  /// title never gets squeezed.
  Widget _buildScheduleTile(OperationalScheduleModel schedule, bool narrow) {
    final isDeleted = schedule.isDeleted;
    final statusTone = AppTone.fromColor(_getStatusColor(schedule.status));

    final statusBadge = AppStatusBadge(
      label: schedule.statusCategoryDisplay,
      tone: statusTone,
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.edit_outlined, size: 20),
          tooltip: 'Update Schedule',
          onPressed: schedule.isActive ? () {
            _showUpdateScheduleDialog(schedule);
          } : null,
        ),
        Tooltip(
          message: schedule.isActive ? 'Deactivate' : 'Activate',
          child: Switch(
            value: schedule.isActive,
            onChanged: (value) {
              _showToggleConfirmation(schedule, value);
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
          tooltip: 'Delete Schedule',
          onPressed: () {
            _showDeleteScheduleDialog(schedule);
          },
        ),
      ],
    );

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          schedule.scheduleName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
            decoration: isDeleted ? TextDecoration.lineThrough : null,
            color: isDeleted ? AppColors.textTertiary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${schedule.branchName} - ${schedule.hubName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            color: isDeleted ? AppColors.textMuted : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          schedule.recurrenceType == ScheduleRecurrenceType.oneTime
              ? '${DateFormat('dd/MM/yyyy').format(schedule.scheduledDate)} • ${schedule.startTime} - ${schedule.endTime}'
              : schedule.recurrenceEndDate != null
                  ? '${DateFormat('dd/MM/yyyy').format(schedule.scheduledDate)} - ${DateFormat('dd/MM/yyyy').format(schedule.recurrenceEndDate!)} • ${schedule.startTime} - ${schedule.endTime}'
                  : '${DateFormat('dd/MM/yyyy').format(schedule.scheduledDate)} - Ongoing • ${schedule.startTime} - ${schedule.endTime}',
          style: TextStyle(
            fontSize: 12.5,
            color: isDeleted ? AppColors.textMuted : AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppStatusBadge(
              label: _getRecurrenceDisplay(schedule),
              tone: AppTone.info,
              icon: Icons.repeat,
            ),
            AppStatusBadge(
              label: _getTimeDisplay(schedule),
              tone: AppTone.success,
              icon: Icons.schedule,
            ),
            if (schedule.recurrenceType != ScheduleRecurrenceType.oneTime && schedule.recurrenceEndDate != null)
              Text(
                'Until ${DateFormat('dd/MM/yyyy').format(schedule.recurrenceEndDate!)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
            Text(
              '${schedule.visibilityScopeDisplay} • ${schedule.totalProducts} products',
              style: TextStyle(
                fontSize: 12.5,
                color: isDeleted ? AppColors.textMuted : AppColors.textSecondary,
              ),
            ),
          ],
        ),
        if (narrow) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Flexible(child: statusBadge),
              const Spacer(),
              actions,
            ],
          ),
        ],
      ],
    );

    return AppSurface(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: EdgeInsets.symmetric(
            horizontal: narrow ? AppSpacing.md : AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          childrenPadding: EdgeInsets.zero,
          leading: narrow
              ? null
              : Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusTone.background,
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Icon(
                    _getStatusIcon(schedule.status),
                    color: statusTone.foreground,
                    size: 22,
                  ),
                ),
          title: details,
          trailing: narrow
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    statusBadge,
                    const SizedBox(width: AppSpacing.sm),
                    actions,
                  ],
                ),
          children: [
            const Divider(height: 1),
            Padding(
              padding: EdgeInsets.all(narrow ? AppSpacing.md : AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (schedule.visibilityScope == ScheduleVisibilityScope.selectedApartments &&
                      schedule.selectedApartmentNames.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppFormSectionLabel('Apartments'),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: schedule.selectedApartmentNames
                              .map((name) => Chip(label: Text(name)))
                              .toList(),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    ),
                  const AppFormSectionLabel('Products'),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: AppRadius.mdAll,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < schedule.products.length; i++)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.md,
                            ),
                            decoration: BoxDecoration(
                              color: i.isEven ? AppColors.surface : AppColors.surfaceMuted,
                              border: i == schedule.products.length - 1
                                  ? null
                                  : const Border(bottom: BorderSide(color: AppColors.border)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        schedule.products[i].productName,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        schedule.products[i].productCategory,
                                        style: const TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
                                      ),
                                      if (schedule.products[i].farmerName != null)
                                        Text(
                                          'Farmer: ${schedule.products[i].farmerName}',
                                          style: const TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Text(
                                  '₹${schedule.products[i].price.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(ScheduleStatus status) {
    switch (status) {
      case ScheduleStatus.pending:
        return Colors.orange;
      case ScheduleStatus.inProgress:
        return Colors.blue;
      case ScheduleStatus.completed:
        return Colors.green;
      case ScheduleStatus.cancelled:
        return Colors.red;
    }
  }

  String _getRecurrenceDisplay(OperationalScheduleModel schedule) {
    switch (schedule.recurrenceType) {
      case ScheduleRecurrenceType.oneTime:
        return 'One Time';
      case ScheduleRecurrenceType.daily:
        return 'Daily';
      case ScheduleRecurrenceType.weekly:
        if (schedule.recurrenceDaysOfWeek.isNotEmpty) {
          final days = schedule.recurrenceDaysOfWeek.map((d) {
            switch (d) {
              case 1: return 'Mon';
              case 2: return 'Tue';
              case 3: return 'Wed';
              case 4: return 'Thu';
              case 5: return 'Fri';
              case 6: return 'Sat';
              case 7: return 'Sun';
              default: return '';
            }
          }).join(', ');
          return 'Weekly ($days)';
        }
        return 'Weekly';
      case ScheduleRecurrenceType.customDays:
        return 'Custom';
    }
  }

  String _getTimeDisplay(OperationalScheduleModel schedule) {
    // Check if it's full day (00:00 - 23:59)
    if (schedule.startTime == '00:00' && schedule.endTime == '23:59') {
      return 'Full Day';
    }
    return '${schedule.startTime} - ${schedule.endTime}';
  }

  IconData _getStatusIcon(ScheduleStatus status) {
    switch (status) {
      case ScheduleStatus.pending:
        return Icons.pending_outlined;
      case ScheduleStatus.inProgress:
        return Icons.play_circle_outline;
      case ScheduleStatus.completed:
        return Icons.check_circle_outline;
      case ScheduleStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  Widget _buildStatCard(String title, String value, String subtitle, IconData icon, Color color) {
    return AppStatCard(
      label: title,
      value: value,
      caption: subtitle,
      icon: icon,
      color: color,
    );
  }

  void _showToggleConfirmation(OperationalScheduleModel schedule, bool newValue) {
    final isActivating = newValue;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isActivating ? 'Activate Schedule' : 'Deactivate Schedule',
          style: TextStyle(
            color: isActivating ? AppColors.primary : AppColors.error,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(
            isActivating
                ? 'Are you sure you want to activate this schedule? Products will become visible to customers.'
                : 'Are you sure you want to deactivate this schedule? Products will be hidden from customers.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                final user = ref.read(currentUserProvider).value;
                if (user == null) return;

                final repository = ref.read(operationalScheduleRepositoryProvider);
                final updatedSchedule = schedule.copyWith(
                  isActive: newValue,
                  updatedAt: DateTime.now(),
                  updatedBy: user.id,
                );
                await repository.updateSchedule(
                  schedule.id,
                  updatedSchedule,
                  user.id,
                  user.role,
                );

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isActivating
                            ? 'Schedule activated successfully'
                            : 'Schedule deactivated successfully',
                      ),
                      backgroundColor: isActivating ? Colors.green : Colors.red,
                    ),
                  );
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
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: isActivating ? AppColors.primary : AppColors.error,
            ),
            child: Text(isActivating ? 'Confirm' : 'Confirm'),
          ),
        ],
      ),
    );
  }

  void _showDeleteScheduleDialog(OperationalScheduleModel schedule) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Schedule'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text('Are you sure you want to delete the schedule for ${schedule.branchName} - ${schedule.hubName}?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final user = ref.read(currentUserProvider).value;
                if (user == null) return;

                final repository = ref.read(operationalScheduleRepositoryProvider);
                await repository.deleteSchedule(schedule.id, user.id, user.role);

                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Schedule deleted successfully'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showUpdateScheduleDialog(OperationalScheduleModel schedule) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => UpdateOperationalScheduleDialog(schedule: schedule),
    ).then((result) {
      if (result == true) {
        ref.invalidate(scheduleStatsProvider);
      }
    });
  }

}

class _ProductManagementContent extends ConsumerStatefulWidget {
  const _ProductManagementContent();

  @override
  ConsumerState<_ProductManagementContent> createState() => _ProductManagementContentState();
}

class _ProductManagementContentState extends ConsumerState<_ProductManagementContent> {
  String? selectedCategoryFilter;
  String? selectedFarmerFilter;
  String productSearchQuery = '';

  Widget _buildStatCard(String title, String value, String subtitle, IconData icon, Color color) {
    return AppStatCard(
      label: title,
      value: value,
      caption: subtitle,
      icon: icon,
      color: color,
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final farmersAsync = ref.watch(farmersStreamProvider);

    // Header
    final header = AppPageHeader(
      title: 'Product Management',
      subtitle: 'Catalogue, pricing, stock and farmer assignment for every product.',
      breadcrumbs: const ['Dashboard', 'Product Management'],
      actions: [
        OutlinedButton.icon(
          onPressed: () => BulkUploadDialog.show(context),
          icon: const Icon(Icons.upload_file_outlined, size: 20),
          label: const Text('Bulk Upload'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            showDialog(
              context: context,
              builder: (context) => const AddProductDialog(),
            );
          },
          icon: const Icon(Icons.add, size: 20),
          label: const Text('Add Product'),
        ),
      ],
    );

    // Filters
    final filters = LayoutBuilder(
      builder: (context, constraints) {
        final searchField = TextFormField(
          initialValue: productSearchQuery,
          decoration: const InputDecoration(
            hintText: 'Search by name or category',
            prefixIcon: Icon(Icons.search, size: 20),
          ),
          onChanged: (value) {
            setState(() {
              productSearchQuery = value;
            });
          },
        );

        const filterLoading = SizedBox(
          height: 48,
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );

        final categoryFilter = categoriesAsync.when(
            data: (categories) {
              final activeCategories = categories
                  .where((cat) => !cat.isDeleted && cat.isActive)
                  .toList();

              return DropdownButtonFormField<String>(
                value: selectedCategoryFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  hintText: 'All Categories',
                  prefixIcon: Icon(Icons.category_outlined, size: 20),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All Categories'),
                  ),
                  ...activeCategories.map((category) => DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name, overflow: TextOverflow.ellipsis),
                  ),),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedCategoryFilter = value;
                  });
                },
              );
            },
            loading: () => filterLoading,
            error: (_, __) => const _InlineError(message: 'Error loading categories'),
          );

        final farmerFilter = farmersAsync.when(
            data: (farmers) {
              final activeFarmers = farmers
                  .where((farmer) => !farmer.isDeleted && farmer.isActive)
                  .toList();

              return DropdownButtonFormField<String>(
                value: selectedFarmerFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Farmer',
                  hintText: 'All Farmers',
                  prefixIcon: Icon(Icons.agriculture_outlined, size: 20),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All Farmers'),
                  ),
                  ...activeFarmers.map((farmer) => DropdownMenuItem(
                    value: farmer.id,
                    child: Text(farmer.effectiveName, overflow: TextOverflow.ellipsis),
                  ),),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedFarmerFilter = value;
                  });
                },
              );
            },
            loading: () => filterLoading,
            error: (_, __) => const _InlineError(message: 'Error loading farmers'),
          );

        final clearButton = TextButton.icon(
          onPressed: () {
            setState(() {
              selectedCategoryFilter = null;
              selectedFarmerFilter = null;
              productSearchQuery = '';
            });
          },
          icon: const Icon(Icons.clear, size: 18),
          label: const Text('Clear Filters'),
        );

        final isNarrow = constraints.maxWidth < 800;

        if (!isNarrow) {
          return Row(
            children: [
              Expanded(flex: 3, child: searchField),
              const SizedBox(width: AppSpacing.md),
              Expanded(flex: 2, child: categoryFilter),
              const SizedBox(width: AppSpacing.md),
              Expanded(flex: 2, child: farmerFilter),
              const SizedBox(width: AppSpacing.sm),
              clearButton,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            searchField,
            const SizedBox(height: AppSpacing.md),
            categoryFilter,
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: farmerFilter),
                const SizedBox(width: AppSpacing.sm),
                clearButton,
              ],
            ),
          ],
        );
      },
    );

    // Product List
    return productsAsync.when(
              data: (products) {
                // Apply filters
                final List<ProductModel> filteredProducts = List<ProductModel>.from(products);
                
                // Get category name from selected category ID
                String? selectedCategoryName;
                if (selectedCategoryFilter != null) {
                  final categories = categoriesAsync.value ?? [];
                  final selectedCategory = categories.firstWhere(
                    (cat) => cat.id == selectedCategoryFilter,
                    orElse: () => CategoryModel(
                      id: '',
                      name: '',
                      description: '',
                      isActive: true,
                      isDeleted: false,
                      createdAt: DateTime.now(),
                      createdBy: '',
                    ),
                  );
                  selectedCategoryName = selectedCategory.name;
                }
                
                if (selectedCategoryName != null && selectedCategoryName.isNotEmpty) {
                  filteredProducts.clear();
                  filteredProducts.addAll(
                    products.where((p) => p.category == selectedCategoryName).toList()
                  );
                }
                if (selectedFarmerFilter != null) {
                  final currentProducts = List<ProductModel>.from(filteredProducts);
                  filteredProducts.clear();
                  filteredProducts.addAll(
                    currentProducts.where((p) => p.farmerId == selectedFarmerFilter).toList()
                  );
                }
                if (productSearchQuery.trim().isNotEmpty) {
                  final query = productSearchQuery.trim().toLowerCase();
                  final currentProducts = List<ProductModel>.from(filteredProducts);
                  filteredProducts.clear();
                  filteredProducts.addAll(
                    currentProducts.where((p) =>
                        p.name.toLowerCase().contains(query) ||
                        p.displayName.toLowerCase().contains(query) ||
                        p.category.toLowerCase().contains(query))
                  );
                }

                // Calculate stats from filtered products
                final totalProducts = filteredProducts.length;
                final activeProducts = filteredProducts.where((p) => p.isActive).length;
                final inactiveProducts = filteredProducts.where((p) => !p.isActive).length;
                final deletedProducts = filteredProducts.where((p) => p.isDeleted).length;
                final totalStock = filteredProducts.fold<int>(0, (sum, p) => sum + p.stockQuantity);
                
                // Stats Cards
                final stats = AppStatGrid(
                  minTileWidth: 180,
                  children: [
                    _buildStatCard(
                      'Total Products',
                      totalProducts.toString(),
                      'Filtered Results',
                      Icons.inventory_2_outlined,
                      Colors.green,
                    ),
                    _buildStatCard(
                      'Active Products',
                      activeProducts.toString(),
                      'Currently Active',
                      Icons.check_circle_outline,
                      Colors.green,
                    ),
                    _buildStatCard(
                      'Inactive Products',
                      inactiveProducts.toString(),
                      'Not Active',
                      Icons.cancel_outlined,
                      Colors.red,
                    ),
                    _buildStatCard(
                      'Deleted Products',
                      deletedProducts.toString(),
                      'Soft Deleted',
                      Icons.delete_outline,
                      Colors.grey,
                    ),
                    _buildStatCard(
                      'Total Stock',
                      totalStock.toString(),
                      'All Products',
                      Icons.warehouse_outlined,
                      Colors.purple,
                    ),
                  ],
                );

                // Product List
                if (filteredProducts.isEmpty) {
                  return _AdminTabLayout<ProductModel>(
                    header: header,
                    sections: [filters, stats],
                    placeholder: const AppSurface(
                      child: AppEmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'No Products Found',
                        message: 'Try adjusting your filters or add a new product',
                      ),
                    ),
                  );
                }

                return _AdminTabLayout<ProductModel>(
                  header: header,
                  sections: [filters, stats],
                  listTitle: 'Products',
                  listCount: filteredProducts.length,
                  items: filteredProducts,
                  columns: _productColumns(),
                );
              },
              loading: () => _AdminTabLayout<ProductModel>(
                header: header,
                sections: [filters],
                placeholder: const AppLoadingState(),
              ),
              error: (error, stack) => _AdminTabLayout<ProductModel>(
                header: header,
                sections: [filters],
                placeholder: AppSurface(
                  child: AppErrorState(
                    title: 'Error loading products',
                    message: '$error',
                  ),
                ),
              ),
            );
  }

  List<AppTableColumn<ProductModel>> _productColumns() {
    return [
      AppTableColumn<ProductModel>(
        label: 'Product',
        flex: 4,
        cellBuilder: (context, product) {
          final isDeleted = product.isDeleted;
          final tone = isDeleted
              ? AppTone.neutral
              : (product.isActive ? AppTone.success : AppTone.error);
          return Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tone.background,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md - 1),
                  child: Image.network(
                    ImageUrlHelper.getSafeImageUrl(product.imageUrl),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Icon(
                        product.imageUrl.isEmpty
                            ? Icons.image_not_supported
                            : Icons.broken_image,
                        size: 20,
                        color: tone.foreground,
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        decoration: isDeleted ? TextDecoration.lineThrough : null,
                        color: isDeleted ? AppColors.textTertiary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDeleted ? AppColors.textMuted : AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      AppTableColumn<ProductModel>(
        label: 'Category',
        flex: 2,
        cellBuilder: (context, product) => _CellText(product.category, muted: product.isDeleted),
      ),
      AppTableColumn<ProductModel>(
        label: 'Price',
        flex: 2,
        cellBuilder: (context, product) => _CellText(
          '₹${product.price.toStringAsFixed(2)}/${product.unit}',
          muted: product.isDeleted,
        ),
      ),
      AppTableColumn<ProductModel>(
        label: 'Farmer',
        flex: 2,
        cellBuilder: (context, product) => Consumer(
          builder: (context, ref, child) {
            final farmersAsync = ref.watch(farmersStreamProvider);
            return farmersAsync.when(
              data: (farmers) {
                String farmerName = 'Not Assigned';
                if (product.farmerId != null && product.farmerId!.isNotEmpty) {
                  final farmer = farmers.firstWhere(
                    (f) => f.id == product.farmerId,
                    orElse: () => FarmerModel(
                      id: '',
                      name: 'Unknown Farmer',
                      phone: '',
                      email: '',
                      address: '',
                      location: '',
                      isActive: true,
                      isDeleted: false,
                      createdAt: DateTime.now(),
                      createdBy: '',
                    ),
                  );
                  farmerName = farmer.effectiveName;
                }
                return _CellText(farmerName, muted: product.isDeleted);
              },
              loading: () => _CellText('', muted: product.isDeleted),
              error: (_, __) => _CellText('', muted: product.isDeleted),
            );
          },
        ),
      ),
      AppTableColumn<ProductModel>(
        label: 'Stock',
        flex: 1,
        cellBuilder: (context, product) => _CellText('${product.stockQuantity}', muted: product.isDeleted),
      ),
      AppTableColumn<ProductModel>(
        label: 'Status',
        width: 112,
        cellBuilder: (context, product) => _EntityStatusBadge(
          isDeleted: product.isDeleted,
          isActive: product.isActive,
        ),
      ),
      AppTableColumn<ProductModel>(
        label: 'Actions',
        width: _kActionsColumnWidth,
        isActions: true,
        alignment: Alignment.centerRight,
        cellBuilder: (context, product) {
          final isDeleted = product.isDeleted;
          if (isDeleted) {
            return _RestoreButton(
              onPressed: () async {
                try {
                  final user = ref.read(currentUserProvider).value;
                  if (user == null) return;

                  final repository = ref.read(productRepositoryProvider);
                  await repository.restoreProduct(
                    product.id,
                    user.id,
                    user.role,
                  );

                  ref.invalidate(productStatsProvider);

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Product restored successfully'),
                        backgroundColor: Colors.green,
                      ),
                    );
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
              },
            );
          }
          return _EditDeleteActions(
            onEdit: () {
              showDialog(
                context: context,
                builder: (context) => EditProductDialog(
                  product: product,
                ),
              );
            },
            onDelete: () {
              showDialog(
                context: context,
                builder: (context) => DeleteProductDialog(
                  product: product,
                ),
              );
            },
          );
        },
      ),
    ];
  }

}

// ---------------------------------------------------------------------------
// Shared presentation helpers for the admin management tabs.
// ---------------------------------------------------------------------------

/// Content width under which a tab switches to its phone layout: the whole
/// tab scrolls as one unit and list rows become cards. Matches
/// [AppDataTable.cardBreakpoint].
const double _kTabCardBreakpoint = 720;

/// Height under which a tab scrolls as one unit even on wide screens, so the
/// list is never squeezed below the header and KPI cards.
const double _kTabMinListHeight = 620;

/// Fixed width of the row-actions column (edit/delete or restore).
const double _kActionsColumnWidth = 132;

/// Responsive frame for an admin list tab.
///
///  * Wide and tall: [header] and [sections] on top, the list fills the rest
///    of the height (an [AppDataTable] that scrolls itself).
///  * Narrow (< 720 content width) or short: the whole tab is one
///    [CustomScrollView]; on narrow widths rows are built lazily as cards.
///
/// [placeholder] replaces the list (loading / empty / error).
class _AdminTabLayout<T> extends StatelessWidget {
  const _AdminTabLayout({
    required this.header,
    this.sections = const [],
    this.listTitle,
    this.listCount,
    this.items,
    this.columns = const [],
    this.placeholder,
  });

  final Widget header;
  final List<Widget> sections;
  final String? listTitle;
  final int? listCount;
  final List<T>? items;
  final List<AppTableColumn<T>> columns;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final padding = context.pagePadding;
    final gap = context.sectionGap;

    return LayoutBuilder(
      builder: (context, constraints) {
        final extra = constraints.maxWidth > ResponsiveBreakpoints.contentMaxWidth
            ? (constraints.maxWidth - ResponsiveBreakpoints.contentMaxWidth) / 2
            : 0.0;
        final hPad = padding.left + extra;
        final contentWidth = constraints.maxWidth - hPad * 2;
        final narrow = contentWidth < _kTabCardBreakpoint;
        final short = constraints.maxHeight < _kTabMinListHeight;

        final top = <Widget>[
          header,
          for (final section in sections) ...[
            SizedBox(height: gap),
            section,
          ],
          SizedBox(height: gap),
          if (listTitle != null && placeholder == null) ...[
            _ListHeading(title: listTitle!, count: listCount),
            const SizedBox(height: AppSpacing.md),
          ],
        ];

        final list = items;

        if (narrow || short) {
          Widget listSliver;
          if (placeholder != null || list == null) {
            listSliver = SliverToBoxAdapter(child: placeholder ?? const SizedBox.shrink());
          } else if (narrow) {
            listSliver = SliverList.separated(
              itemCount: list.length,
              itemBuilder: (context, index) => AppDataTable<T>(
                items: [list[index]],
                columns: columns,
                shrinkWrap: true,
                cardBreakpoint: double.infinity,
              ),
              separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
            );
          } else {
            listSliver = SliverToBoxAdapter(
              child: AppDataTable<T>(
                items: list,
                columns: columns,
                shrinkWrap: true,
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, padding.top, hPad, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: top,
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, padding.bottom),
                sliver: listSliver,
              ),
            ],
          );
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(hPad, padding.top, hPad, padding.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...top,
              Expanded(
                child: placeholder ??
                    AppDataTable<T>(
                      items: list ?? const [],
                      columns: columns,
                    ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "Branches  12" heading above a list.
class _ListHeading extends StatelessWidget {
  const _ListHeading({required this.title, this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: AppSpacing.sm),
          AppStatusBadge(label: '$count', tone: AppTone.neutral, dot: false),
        ],
      ],
    );
  }
}

/// First column of an entity row: tinted icon, name and an optional caption.
/// Deleted rows are struck through and muted.
class _EntityNameCell extends StatelessWidget {
  const _EntityNameCell({
    required this.name,
    required this.icon,
    required this.isDeleted,
    required this.isActive,
    this.caption,
  });

  final String name;
  final IconData icon;
  final bool isDeleted;
  final bool isActive;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final tone = isDeleted
        ? AppTone.neutral
        : (isActive ? AppTone.success : AppTone.error);

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: tone.background,
            borderRadius: AppRadius.mdAll,
          ),
          child: Icon(
            isDeleted ? Icons.delete_forever_outlined : icon,
            size: 20,
            color: tone.foreground,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  decoration: isDeleted ? TextDecoration.lineThrough : null,
                  color: isDeleted ? AppColors.textTertiary : AppColors.textPrimary,
                ),
              ),
              if (caption != null && caption!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDeleted ? AppColors.textMuted : AppColors.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Plain table cell text with an optional second line.
class _CellText extends StatelessWidget {
  const _CellText(this.text, {this.secondary, this.muted = false});

  final String text;
  final String? secondary;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final primary = Text(
      text.isEmpty ? '—' : text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13.5,
        color: muted ? AppColors.textMuted : AppColors.textSecondary,
      ),
    );
    if (secondary == null || secondary!.isEmpty) return primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        primary,
        const SizedBox(height: 2),
        Text(
          secondary!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            color: muted ? AppColors.textMuted : AppColors.textTertiary,
          ),
        ),
      ],
    );
  }
}

/// Active / Inactive / Deleted pill used by every entity list.
class _EntityStatusBadge extends StatelessWidget {
  const _EntityStatusBadge({required this.isDeleted, required this.isActive});

  final bool isDeleted;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    if (isDeleted) {
      return const AppStatusBadge(label: 'Deleted', tone: AppTone.neutral);
    }
    return AppStatusBadge(
      label: isActive ? 'Active' : 'Inactive',
      tone: isActive ? AppTone.success : AppTone.error,
    );
  }
}

/// Edit + delete icon buttons for a row.
class _EditDeleteActions extends StatelessWidget {
  const _EditDeleteActions({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Edit',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: onEdit,
        ),
        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
          onPressed: onDelete,
        ),
      ],
    );
  }
}

/// Restore action for soft-deleted rows.
class _RestoreButton extends StatelessWidget {
  const _RestoreButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.restore, size: 18),
      label: const Text('Restore'),
    );
  }
}

/// Compact inline error (e.g. when KPI stats fail to load).
class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 20, color: AppColors.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}
