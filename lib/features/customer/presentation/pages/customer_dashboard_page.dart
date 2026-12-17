import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/f2c_logo.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:f2c/features/admin/models/customer_model.dart';
import 'package:f2c/features/customer/models/cart_item_model.dart';
import 'package:f2c/features/customer/providers/customer_providers.dart';
import 'package:f2c/features/customer/providers/schedule_cart_provider.dart';
import 'package:f2c/features/customer/presentation/pages/cart_page.dart';
import 'package:f2c/features/customer/presentation/pages/order_history_page_new.dart';
import 'package:f2c/features/admin/models/operational_schedule_model.dart';
import 'package:f2c/features/admin/models/product_model.dart';

class CustomerDashboardPage extends ConsumerStatefulWidget {
  const CustomerDashboardPage({super.key});

  @override
  ConsumerState<CustomerDashboardPage> createState() =>
      _CustomerDashboardPageState();
}

class _CustomerDashboardPageState extends ConsumerState<CustomerDashboardPage> {
  String _selectedCategory = 'All';
  String? _selectedFarmer;
  String _searchQuery = '';
  final ScrollController _scrollController = ScrollController();
  bool _showAppBarShadow = false;
  final GlobalKey _searchFieldKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.offset > 10 && !_showAppBarShadow) {
        setState(() => _showAppBarShadow = true);
      } else if (_scrollController.offset <= 10 && _showAppBarShadow) {
        setState(() => _showAppBarShadow = false);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Get display string for delivery date based on schedule type
  String _getDeliveryDateDisplay(OperationalScheduleModel schedule) {
    // One-time delivery slot - show the actual delivery date
    if (schedule.deliverySlotType == ScheduleRecurrenceType.oneTime) {
      final date = schedule.deliveryDate ?? schedule.scheduledDate;
      return DateFormat('EEE, dd MMM yyyy').format(date);
    }

    // Daily delivery slot
    if (schedule.deliverySlotType == ScheduleRecurrenceType.daily) {
      return 'Every Day';
    }

    // Weekly/custom delivery slot - show delivery day(s) of week
    if (schedule.deliverySlotType == ScheduleRecurrenceType.weekly ||
        schedule.deliverySlotType == ScheduleRecurrenceType.customDays) {
      final daysOfWeek = schedule.deliveryDaysOfWeek.isNotEmpty
          ? schedule.deliveryDaysOfWeek
          : schedule.recurrenceDaysOfWeek;

      if (daysOfWeek.isEmpty) {
        return 'No delivery days set';
      }

      // Convert day numbers to day names
      // Note: deliveryDaysOfWeek uses 0-6 (Sun-Sat), but handle both 0-6 and 1-7 formats
      final dayNames = [
        'Sunday',
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday'
      ];
      final sortedDays = List<int>.from(daysOfWeek)..sort();
      final dayNamesList =
          sortedDays.where((day) => day >= 0 && day <= 7).map((day) {
        // Handle both 0-6 (Sun-Sat) and 1-7 (Mon-Sun) formats
        // 0 = Sunday, 1 = Monday, ..., 6 = Saturday
        // 7 = Sunday (alternative format)
        final index = day == 7 ? 0 : day.clamp(0, 6);
        return dayNames[index];
      }).toList();

      // Format based on number of days
      if (dayNamesList.length == 1) {
        return 'Every ${dayNamesList[0]}';
      } else if (dayNamesList.length == 7) {
        return 'Every Day';
      } else if (dayNamesList.length <= 3) {
        return dayNamesList.join(', ');
      } else {
        // Show first 2 days and count
        return '${dayNamesList[0]}, ${dayNamesList[1]} +${dayNamesList.length - 2} more';
      }
    }

    // Fallback to showing next occurrence date
    final date = _getNextOccurrenceDate(schedule);
    return DateFormat('EEE, dd MMM yyyy').format(date);
  }

  // Calculate the next occurrence date for a schedule based on its recurrence type
  DateTime _getNextOccurrenceDate(OperationalScheduleModel schedule) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    print(
        'DEBUG _getNextOccurrenceDate: schedule=${schedule.scheduleName}, recurrenceType=${schedule.recurrenceType}, recurrenceDaysOfWeek=${schedule.recurrenceDaysOfWeek}, today.weekday=${today.weekday}');

    // For one-time schedules, return the scheduled date
    if (schedule.recurrenceType == ScheduleRecurrenceType.oneTime) {
      final result = schedule.deliveryDate ?? schedule.scheduledDate;
      print('DEBUG: One-time schedule, returning $result');
      return result;
    }

    // For daily schedules, return today if within range, otherwise start date
    if (schedule.recurrenceType == ScheduleRecurrenceType.daily) {
      final scheduleDate = DateTime(
        schedule.scheduledDate.year,
        schedule.scheduledDate.month,
        schedule.scheduledDate.day,
      );

      if (today.isBefore(scheduleDate)) {
        print(
            'DEBUG: Daily schedule, today before start, returning $scheduleDate');
        return scheduleDate;
      }
      print('DEBUG: Daily schedule, returning today $today');
      return today;
    }

    // For weekly and custom days schedules, find the next matching day
    if (schedule.recurrenceType == ScheduleRecurrenceType.weekly ||
        schedule.recurrenceType == ScheduleRecurrenceType.customDays) {
      final scheduleDate = DateTime(
        schedule.scheduledDate.year,
        schedule.scheduledDate.month,
        schedule.scheduledDate.day,
      );

      // Use deliveryDaysOfWeek if available, otherwise fall back to recurrenceDaysOfWeek
      final daysOfWeek = schedule.deliveryDaysOfWeek.isNotEmpty
          ? schedule.deliveryDaysOfWeek
          : schedule.recurrenceDaysOfWeek;

      // Start from today or schedule start date, whichever is later
      var checkDate = today.isBefore(scheduleDate) ? scheduleDate : today;
      print(
          'DEBUG: Weekly/Custom schedule, starting check from $checkDate, deliveryDaysOfWeek=${schedule.deliveryDaysOfWeek}, using daysOfWeek=$daysOfWeek');

      // Look for the next occurrence within the next 14 days (2 weeks to ensure we find it)
      for (int i = 0; i < 14; i++) {
        // deliveryDaysOfWeek is stored as 1=Mon..7=Sun, same as DateTime.weekday
        final checkWeekday = checkDate.weekday;
        print(
            'DEBUG: Checking day $i: checkDate=$checkDate, weekday=${checkDate.weekday}, converted=$checkWeekday, contains=${daysOfWeek.contains(checkWeekday)}');
        if (daysOfWeek.contains(checkWeekday)) {
          print('DEBUG: Found matching day: $checkDate');
          return checkDate;
        }
        checkDate = checkDate.add(const Duration(days: 1));
      }

      // Fallback to scheduled date
      print(
          'DEBUG: No matching day found, returning scheduleDate $scheduleDate');
      return scheduleDate;
    }

    final fallback = schedule.deliveryDate ?? schedule.scheduledDate;
    print('DEBUG: Fallback, returning $fallback');
    return fallback;
  }

  // Calculate the last day when ordering is available (max day in recurrenceDaysOfWeek)
  DateTime _getLastOrderingDate(OperationalScheduleModel schedule) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // For one-time schedules, return the scheduled date
    if (schedule.recurrenceType == ScheduleRecurrenceType.oneTime) {
      return schedule.scheduledDate;
    }

    // For daily schedules, ordering is available every day, so return today
    if (schedule.recurrenceType == ScheduleRecurrenceType.daily) {
      final scheduleDate = DateTime(
        schedule.scheduledDate.year,
        schedule.scheduledDate.month,
        schedule.scheduledDate.day,
      );

      if (today.isBefore(scheduleDate)) {
        return scheduleDate;
      }
      return today;
    }

    // For weekly and custom days schedules, the last ordering day is the
    // FURTHEST upcoming occurrence of any recurrence day — not the
    // numerically largest day number. Using max() breaks windows that
    // cross the week boundary (e.g. [7,1] = Sun+Mon, where Monday comes
    // after Sunday but 1 < 7).
    if (schedule.recurrenceType == ScheduleRecurrenceType.weekly ||
        schedule.recurrenceType == ScheduleRecurrenceType.customDays) {
      if (schedule.recurrenceDaysOfWeek.isEmpty) {
        return schedule.scheduledDate;
      }

      final scheduleDate = DateTime(
        schedule.scheduledDate.year,
        schedule.scheduledDate.month,
        schedule.scheduledDate.day,
      );

      // Start from today or schedule start date, whichever is later
      final startDate = today.isBefore(scheduleDate) ? scheduleDate : today;

      // Furthest upcoming occurrence of any ordering day.
      // Dart weekday: 1=Monday ... 7=Sunday; % result is non-negative.
      var cutoffDate = startDate;
      for (final day in schedule.recurrenceDaysOfWeek) {
        final daysAhead = (day - startDate.weekday) % 7;
        final occurrence = startDate.add(Duration(days: daysAhead));
        if (occurrence.isAfter(cutoffDate)) {
          cutoffDate = occurrence;
        }
      }
      return cutoffDate;
    }

    return schedule.scheduledDate;
  }

  // Check if schedule is past cutoff time
  bool _isPastCutoff(OperationalScheduleModel schedule) {
    final now = DateTime.now();
    final cutoffDate = _getLastOrderingDate(schedule);

    // Parse end time
    try {
      final timeParts = schedule.endTime.split(':');
      if (timeParts.length >= 2) {
        final hour = int.parse(timeParts[0]);
        final minute = int.parse(timeParts[1]);
        final cutoffDateTime = DateTime(
          cutoffDate.year,
          cutoffDate.month,
          cutoffDate.day,
          hour,
          minute,
        );
        return now.isAfter(cutoffDateTime);
      }
    } catch (e) {
      print('Error parsing time: $e');
    }

    return false;
  }

  // Get time remaining until cutoff
  String _getTimeRemaining(OperationalScheduleModel schedule) {
    final now = DateTime.now();
    final cutoffDate = _getLastOrderingDate(schedule);

    try {
      final timeParts = schedule.endTime.split(':');
      if (timeParts.length >= 2) {
        final hour = int.parse(timeParts[0]);
        final minute = int.parse(timeParts[1]);
        final cutoffDateTime = DateTime(
          cutoffDate.year,
          cutoffDate.month,
          cutoffDate.day,
          hour,
          minute,
        );

        if (now.isAfter(cutoffDateTime)) {
          return 'Cutoff passed';
        }

        final duration = cutoffDateTime.difference(now);
        final hours = duration.inHours;
        final minutes = duration.inMinutes.remainder(60);

        if (hours > 24) {
          final days = hours ~/ 24;
          return '$days day${days > 1 ? 's' : ''} left';
        } else if (hours > 0) {
          return '$hours hr${hours > 1 ? 's' : ''} $minutes min left';
        } else {
          return '$minutes min left';
        }
      }
    } catch (e) {
      print('Error calculating time: $e');
    }

    return '';
  }

  int _getCrossAxisCount(double width) {
    if (width < 600) return 2; // Mobile - 2 columns
    if (width < 900) return 3; // Tablet
    if (width < 1200) return 4; // Small desktop
    return 5; // Large desktop
  }

  bool _isMobile(double width) => width < 600;

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Good Morning,';
    } else if (hour < 17) {
      return 'Good Afternoon,';
    } else {
      return 'Good Evening,';
    }
  }

  bool _isDiscreteUnit(String unit) {
    final discreteUnits = [
      'box',
      'piece',
      'bunch',
      'packet',
      'dozen',
      'unit',
      'pcs',
      'set'
    ];
    final unitLower = unit.toLowerCase();

    // Check if it's a discrete unit
    if (discreteUnits.contains(unitLower)) return true;

    // Check for gram-based units (e.g., 50g, 100g, 250g)
    // These should be treated as discrete (increment by whole units)
    final gramMatch =
        RegExp(r'^(\d+(?:\.\d+)?)\s*g(?:ram)?s?$').firstMatch(unitLower);
    if (gramMatch != null) return true;

    return false;
  }

  double _getQuantityIncrement(String unit) {
    final unitLower = unit.toLowerCase();

    // Discrete units increment by 1
    if (_isDiscreteUnit(unit)) return 1.0;

    // Kg and liter increment by 0.25
    if (unitLower == 'kg' ||
        unitLower.contains('kilogram') ||
        unitLower == 'l' ||
        unitLower.contains('liter')) {
      return 0.25;
    }

    // Default increment
    return 0.25;
  }

  String _formatQuantity(double quantity, String unit) {
    final unitLower = unit.toLowerCase();

    // Check for gram-based units (e.g., 50g, 100g, 250g)
    final gramMatch =
        RegExp(r'^(\d+(?:\.\d+)?)\s*g(?:ram)?s?$').firstMatch(unitLower);
    if (gramMatch != null) {
      final baseGrams = double.parse(gramMatch.group(1)!);
      final totalGrams = (quantity * baseGrams).toInt();
      return '${totalGrams}g';
    }

    // For kg, show fractions or decimals
    if (unitLower == 'kg' || unitLower.contains('kilogram')) {
      if (quantity == 0.25) return '1/4 kg';
      if (quantity == 0.5) return '1/2 kg';
      if (quantity == 0.75) return '3/4 kg';
      if (quantity == quantity.roundToDouble()) {
        return '${quantity.toInt()} kg';
      }
      return '${quantity.toStringAsFixed(2)} kg';
    }

    // For discrete units, show whole numbers
    if (_isDiscreteUnit(unit)) {
      return quantity.toInt().toString();
    }

    // Default: show with 2 decimals
    return quantity.toStringAsFixed(2);
  }

  void _showMobileCart() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CartPage()),
    );
  }

  void _showProductDescription(ProductModel product) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Description',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                product.description,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Widest the storefront grows on large monitors.
  static const double _maxContentWidth = 1440;

  /// Width of the sticky cart summary shown on desktop.
  static const double _cartPanelWidth = 340;

  /// Screen width from which the top bar shows the inline search,
  /// delivery location and labelled actions.
  static const double _wideTopBarMinWidth = 900;

  double _horizontalPadding(double width) {
    if (width < 600) return 16;
    if (width < ResponsiveBreakpoints.desktopMin) return 24;
    return 32;
  }

  @override
  Widget build(BuildContext context) {
    final customerAsync = ref.watch(currentCustomerProvider);
    final schedulesAsync = ref.watch(activeSchedulesProvider);
    final productsAsync = ref.watch(availableProductsProvider);
    final cartCount = ref.watch(cartCountProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: customerAsync.when(
        data: (customer) {
          if (customer == null) {
            return const Center(
                child:
                    Text('Customer profile not found. Please contact admin.'));
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = _isMobile(constraints.maxWidth);
              final showCartPanel =
                  constraints.maxWidth >= ResponsiveBreakpoints.desktopMin;

              final scrollContent = CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Compact greeting strip
                  SliverToBoxAdapter(
                    child: _buildGreetingStrip(customer, constraints.maxWidth),
                  ),

                  // Products Content
                  SliverToBoxAdapter(
                    child: productsAsync.when(
                      data: (products) =>
                          _buildProductList(products, constraints.maxWidth),
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(48.0),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (error, stack) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text('Error: $error'),
                        ),
                      ),
                    ),
                  ),
                ],
              );

              return Column(
                children: [
                  _buildTopBar(customer, cartCount, constraints.maxWidth),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: _maxContentWidth,
                              ),
                              child: showCartPanel
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: scrollContent),
                                        _buildCartPanel(cartCount),
                                      ],
                                    )
                                  : scrollContent,
                            ),
                          ),
                        ),

                        // Bottom cart bar (Mobile)
                        if (isMobile && cartCount > 0)
                          Positioned(
                            bottom: 16,
                            left: 16,
                            right: 16,
                            child: SafeArea(
                              top: false,
                              child: _buildMobileCartBar(cartCount),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('Error: $error')),
      ),
    );
  }

  Widget _buildTopBar(CustomerModel customer, int cartCount, double width) {
    final isWide = width >= _wideTopBarMinWidth;
    final isPhone = _isMobile(width);
    final showLabels = width >= ResponsiveBreakpoints.desktopMin;
    final padding = _horizontalPadding(width);

    final logo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: AppRadius.mdAll,
          child: Container(
            width: 36,
            height: 36,
            color: AppColors.primarySubtle,
            child: const F2CLogo(size: 36, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: AppSpacing.sm + 2),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'F2C',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
                height: 1.1,
                letterSpacing: 0.3,
              ),
            ),
            if (!isPhone)
              const Text(
                'Farm2Community',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textTertiary,
                  height: 1.2,
                ),
              ),
          ],
        ),
      ],
    );

    final deliveryLocation = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.location_on_outlined,
            color: AppColors.primary,
            size: 20,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delivering to',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary,
                  ),
                ),
                Text(
                  customer.apartmentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final ordersButton = showLabels
        ? TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const OrderHistoryPageNew()),
              );
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
            ),
            icon: const Icon(Icons.receipt_long_outlined, size: 20),
            label: const Text('Orders'),
          )
        : IconButton(
            tooltip: 'Orders',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const OrderHistoryPageNew()),
              );
            },
          );

    final cartButton = IconButton(
      tooltip: 'Cart',
      icon: Badge(
        isLabelVisible: cartCount > 0,
        label: Text('$cartCount'),
        child: const Icon(Icons.shopping_bag_outlined),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CartPage()),
        );
      },
    );

    final accountMenu = PopupMenuButton<String>(
      tooltip: 'Account',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        switch (value) {
          case 'cart':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const CartPage()),
            );
            break;
          case 'logout':
            _handleLogout();
            break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                customer.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                customer.apartmentName,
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
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'cart',
          child: Row(
            children: [
              Icon(
                Icons.shopping_bag_outlined,
                size: 20,
                color: AppColors.textSecondary,
              ),
              SizedBox(width: 12),
              Text('Cart'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout, size: 20, color: AppColors.error),
              SizedBox(width: 12),
              Text('Logout', style: TextStyle(color: AppColors.error)),
            ],
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppAvatar(name: customer.name, size: 32),
            if (showLabels) ...[
              const SizedBox(width: AppSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  customer.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const Icon(
                Icons.expand_more,
                size: 18,
                color: AppColors.textTertiary,
              ),
            ],
          ],
        ),
      ),
    );

    final search = _buildSearchField();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(bottom: BorderSide(color: AppColors.border)),
        boxShadow: _showAppBarShadow ? AppShadows.md : null,
      ),
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: padding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 64,
                    child: Row(
                      children: [
                        logo,
                        if (isWide) ...[
                          const SizedBox(width: AppSpacing.xl),
                          deliveryLocation,
                          const SizedBox(width: AppSpacing.xl),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 560),
                                child: search,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                        ] else
                          const Spacer(),
                        ordersButton,
                        const SizedBox(width: AppSpacing.xs),
                        cartButton,
                        const SizedBox(width: AppSpacing.xs),
                        accountMenu,
                      ],
                    ),
                  ),
                  if (!isWide)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: search,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      key: _searchFieldKey,
      onChanged: (value) {
        setState(() {
          _searchQuery = value.toLowerCase();
        });
      },
      decoration: InputDecoration(
        hintText: 'Search products...',
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () {
                  setState(() {
                    _searchQuery = '';
                  });
                },
              )
            : null,
        filled: true,
        fillColor: AppColors.surfaceMuted,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildGreetingStrip(CustomerModel customer, double width) {
    final padding = _horizontalPadding(width);
    final isPhone = _isMobile(width);
    final showLocation = width < _wideTopBarMinWidth;
    final theme = Theme.of(context);

    final greeting = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _getGreeting(),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.primaryHover,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          customer.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: (isPhone
                  ? theme.textTheme.titleLarge
                  : theme.textTheme.headlineSmall)
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Fresh organic food, directly from our farmers at lower prices.',
          style: theme.textTheme.bodyMedium,
        ),
        if (showLocation) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.primarySoft),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                const Text(
                  'Delivering to ',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
                Flexible(
                  child: Text(
                    customer.apartmentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      child: Container(
        padding: EdgeInsets.all(isPhone ? 16 : 24),
        decoration: BoxDecoration(
          color: AppColors.primarySubtle,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.primarySoft),
        ),
        child: Row(
          children: [
            Expanded(child: greeting),
            if (!isPhone) ...[
              const SizedBox(width: AppSpacing.lg),
              Wrap(
                direction: Axis.vertical,
                spacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  _buildTrustPill(Icons.eco_outlined, '100% Organic'),
                  _buildTrustPill(Icons.agriculture_outlined, 'Farm Fresh'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrustPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.primarySoft),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryHover,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCartBar(int cartCount) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.md,
      ),
      child: Material(
        color: AppColors.primary,
        borderRadius: AppRadius.lgAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _showMobileCart,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 32),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Text(
                    '$cartCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'View Cart',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '₹${ref.read(cartTotalProvider).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Desktop: sticky cart summary to the right of the schedules.
  Widget _buildCartPanel(int cartCount) {
    final carts = ref.watch(scheduleCartsProvider).values.toList()
      ..sort((a, b) => a.cutoffDateTime.compareTo(b.cutoffDateTime));
    final cartTotal = ref.watch(cartTotalProvider);
    final theme = Theme.of(context);

    return SizedBox(
      width: _cartPanelWidth,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 32, 32, 32),
        child: Align(
          alignment: Alignment.topCenter,
          child: AppSurface(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.shopping_bag_outlined,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Your Cart',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (cartCount > 0)
                        AppStatusBadge(
                          label:
                              '$cartCount item${cartCount > 1 ? 's' : ''}',
                          tone: AppTone.primary,
                          dot: false,
                        ),
                    ],
                  ),
                ),
                const Divider(),
                if (cartCount == 0)
                  const AppEmptyState(
                    compact: true,
                    icon: Icons.shopping_cart_outlined,
                    title: 'Your cart is empty',
                    message: 'Add items to get started',
                  )
                else ...[
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: carts.length,
                      separatorBuilder: (context, index) => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                      itemBuilder: (context, index) {
                        final cart = carts[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              cart.scheduleName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Delivery: ${DateFormat('EEE, dd MMM').format(cart.deliveryDate)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textTertiary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            for (final item in cart.items.values)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${item.productName} × ${item.formattedQuantity}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      '₹${item.totalPrice.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Total',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Text(
                              '₹${cartTotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const CartPage(),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.shopping_cart_outlined,
                            size: 18,
                          ),
                          label: const Text('View Cart'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductList(
      List<ProductWithSchedule> products, double screenWidth) {
    final isMobile = _isMobile(screenWidth);
    final schedulesAsync = ref.watch(activeSchedulesProvider);
    final padding = _horizontalPadding(screenWidth);
    final theme = Theme.of(context);

    return schedulesAsync.when(
      data: (schedules) {
        if (schedules.isEmpty) {
          return const _AnimatedEmptyState();
        }

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xl),

              // Section Header
              Text(
                'Available Schedules',
                style: theme.textTheme.titleLarge,
              ),

              const SizedBox(height: AppSpacing.md),

              // Category and Farmer Filters
              Builder(
                builder: (context) {
                  // Get products only from active schedules
                  final scheduleProducts = <ProductWithSchedule>[];
                  for (var schedule in schedules) {
                    final productsInSchedule = schedule.products
                        .map((sp) => products.firstWhere(
                              (p) => p.product.id == sp.productId,
                              orElse: () => products.first,
                            ))
                        .toList();
                    scheduleProducts.addAll(productsInSchedule);
                  }

                  // Remove duplicates
                  final uniqueProducts = <String, ProductWithSchedule>{};
                  for (var p in scheduleProducts) {
                    uniqueProducts[p.product.id] = p;
                  }
                  final filteredProducts = uniqueProducts.values.toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Category Filter
                      _buildFilterRow(
                        'Category',
                        [
                          _buildCategoryChip('All'),
                          ..._getCategories(filteredProducts).map(
                              (category) => _buildCategoryChip(category)),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Farmer Filter
                      _buildFilterRow(
                        'Farmer',
                        [
                          _buildFarmerChip(null, 'All Farmers'),
                          ..._getFarmers(filteredProducts).map((farmer) =>
                              _buildFarmerChip(
                                  farmer['id']!, farmer['name']!)),
                        ],
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: AppSpacing.lg),

              // Schedule sections
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: schedules.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: AppSpacing.lg),
                itemBuilder: (context, index) {
                  return _buildScheduleAccordion(
                      schedules[index], products, isMobile);
                },
              ),

              // Footer with version
              const SizedBox(height: AppSpacing.xxl),
              const Divider(),
              const SizedBox(height: AppSpacing.lg),
              const Column(
                children: [
                  Text(
                    'F2C - Farm2Community',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Version 1.0.0',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '© 2024 F2C. All rights reserved.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),

              SizedBox(height: isMobile ? 100 : 48),
            ],
          ),
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(48.0),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text('Error: $error'),
        ),
      ),
    );
  }

  Widget _buildFilterRow(String label, List<Widget> chips) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textTertiary,
            ),
          ),
        ),
        Expanded(
          // Mouse-draggable with scroll arrows on desktop; a plain
          // horizontal scroll view can't be scrolled with a mouse on web.
          child: AppHorizontalScroller(
            spacing: 0, // each chip already carries its own right padding
            children: chips,
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleMeta(
    IconData icon,
    String text, {
    Color color = AppColors.textSecondary,
    FontWeight weight = FontWeight.w500,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12.5,
              color: color,
              fontWeight: weight,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleAccordion(OperationalScheduleModel schedule,
      List<ProductWithSchedule> allProducts, bool isMobile) {
    // Check cutoff status
    final isPastCutoff = _isPastCutoff(schedule);
    final timeRemaining = _getTimeRemaining(schedule);

    // Get products for this schedule
    final scheduleProducts = schedule.products
        .map((sp) => allProducts.firstWhere(
              (p) => p.product.id == sp.productId,
              orElse: () => allProducts.first,
            ))
        .toList();

    // Filter by search query, category, and farmer
    final filteredProducts = scheduleProducts.where((p) {
      // Search filter
      if (_searchQuery.isNotEmpty) {
        final searchLower = _searchQuery.toLowerCase();
        final productName = p.product.displayName.toLowerCase();
        final category = p.product.category.toLowerCase();
        final farmerName = p.farmerName?.toLowerCase() ?? '';
        final matchesSearch = productName.contains(searchLower) ||
            category.contains(searchLower) ||
            farmerName.contains(searchLower);
        if (!matchesSearch) return false;
      }

      // Category filter
      if (_selectedCategory != 'All' &&
          p.product.category != _selectedCategory) {
        return false;
      }

      // Farmer filter
      if (_selectedFarmer != null && p.farmerId != _selectedFarmer) {
        return false;
      }

      return true;
    }).toList()
      // Show products A→Z by the name customers see
      ..sort(
        (a, b) => a.product.displayName
            .toLowerCase()
            .compareTo(b.product.displayName.toLowerCase()),
      );

    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: isPastCutoff
              ? AppColors.error.withValues(alpha: 0.4)
              : AppColors.border,
        ),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: !isPastCutoff,
          tilePadding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 20,
            vertical: 6,
          ),
          childrenPadding: EdgeInsets.zero,
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isPastCutoff
                      ? AppColors.errorSoft
                      : AppColors.primarySoft,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(
                  isPastCutoff ? Icons.lock_clock : Icons.calendar_today_outlined,
                  color: isPastCutoff ? AppColors.error : AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          schedule.scheduleName,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (isPastCutoff)
                          const AppStatusBadge(
                            label: 'CUTOFF PASSED',
                            tone: AppTone.error,
                            icon: Icons.lock,
                          ),
                        AppStatusBadge(
                          label: '${filteredProducts.length} items',
                          tone: AppTone.neutral,
                          dot: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: AppSpacing.lg,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildScheduleMeta(
                          Icons.local_shipping_outlined,
                          'Delivery: ${_getDeliveryDateDisplay(schedule)}',
                          color: AppColors.textPrimary,
                        ),
                        if (schedule.deliveryStartTime != null &&
                            schedule.deliveryEndTime != null)
                          _buildScheduleMeta(
                            Icons.access_time,
                            '${schedule.deliveryStartTime} - ${schedule.deliveryEndTime}',
                          )
                        else
                          _buildScheduleMeta(
                            Icons.access_time,
                            '${schedule.startTime} - ${schedule.endTime}',
                          ),
                        _buildScheduleMeta(
                          Icons.shopping_bag_outlined,
                          'Order by: ${DateFormat('EEE, dd MMM').format(_getLastOrderingDate(schedule))} at ${schedule.endTime}',
                          color: isPastCutoff
                              ? AppColors.error
                              : AppColors.warning,
                          weight: FontWeight.w600,
                        ),
                        if (!isPastCutoff)
                          AppStatusBadge(
                            label: timeRemaining,
                            tone: AppTone.success,
                            icon: Icons.timer_outlined,
                          ),
                        _buildScheduleMeta(
                          Icons.location_on_outlined,
                          schedule.hubName,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          children: [
            const Divider(),
            if (filteredProducts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Center(
                  child: Text(
                    'No products available',
                    style: TextStyle(color: AppColors.textTertiary),
                  ),
                ),
              )
            else
              Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 20),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Phones: compact list tiles. Wider: a product grid.
                    if (constraints.maxWidth < 600) {
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredProducts.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 16),
                        itemBuilder: (context, index) {
                          return _buildScheduleProductItem(
                              filteredProducts[index], schedule, true);
                        },
                      );
                    }

                    const spacing = AppSpacing.lg;
                    final columns = _getCrossAxisCount(constraints.maxWidth);
                    final cellWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) /
                            columns;
                    final imageHeight = cellWidth * 0.72;

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filteredProducts.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: spacing,
                        mainAxisSpacing: spacing,
                        mainAxisExtent: imageHeight + 172,
                      ),
                      itemBuilder: (context, index) {
                        return _buildScheduleProductItem(
                          filteredProducts[index],
                          schedule,
                          false,
                          imageHeight: imageHeight,
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Renders one product either as a compact list tile ([isMobile]) or as
  /// a grid card.
  Widget _buildScheduleProductItem(ProductWithSchedule productWithSchedule,
      OperationalScheduleModel schedule, bool isMobile,
      {double imageHeight = 150}) {
    final product = productWithSchedule.product;
    final scheduleProduct =
        schedule.products.firstWhere((sp) => sp.productId == product.id);
    final carts = ref.watch(scheduleCartsProvider);
    final scheduleCart = carts[schedule.id];
    final cartItem = scheduleCart?.items[product.id];
    final quantity = cartItem?.quantity ?? 0.0;
    final inCart = quantity > 0;
    final isDiscreteUnit =
        cartItem?.isDiscreteUnit ?? _isDiscreteUnit(product.unit);
    final quantityIncrement =
        cartItem?.quantityIncrement ?? _getQuantityIncrement(product.unit);
    final isPastCutoff = _isPastCutoff(schedule);

    void onAdd() {
      try {
        ref.read(scheduleCartsProvider.notifier).addItem(
              schedule,
              CartItemModel(
                productId: product.id,
                productName: product.displayName,
                productCategory: product.category,
                price: scheduleProduct.price,
                quantity: quantityIncrement,
                unit: product.unit,
                imageUrl: product.imageUrl,
                farmerId: scheduleProduct.farmerId,
                farmerName: productWithSchedule.farmerName,
                scheduleId: schedule.id,
                scheduleName: schedule.scheduleName,
                isDiscreteUnit: isDiscreteUnit,
                quantityIncrement: quantityIncrement,
              ),
            );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    void onDecrement() {
      try {
        ref
            .read(scheduleCartsProvider.notifier)
            .decrementQuantity(schedule.id, product.id);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    void onIncrement() {
      try {
        ref
            .read(scheduleCartsProvider.notifier)
            .incrementQuantity(schedule.id, product.id);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    // Add to Cart / stepper / locked state
    Widget action;
    if (isPastCutoff) {
      action = Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.errorSoft,
          borderRadius: AppRadius.mdAll,
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock, size: 14, color: AppColors.error),
            SizedBox(width: 6),
            Text(
              'Cutoff Passed',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ],
        ),
      );
    } else if (!inCart) {
      action = ElevatedButton.icon(
        onPressed: onAdd,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(76, 36),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add'),
      );
    } else {
      action = Container(
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: AppRadius.mdAll,
        ),
        child: Row(
          mainAxisSize: isMobile ? MainAxisSize.min : MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Decrease',
              icon: const Icon(Icons.remove, size: 18),
              color: Colors.white,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onDecrement,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 28),
              child: Text(
                _formatQuantity(quantity, product.unit),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Increase',
              icon: const Icon(Icons.add, size: 18),
              color: Colors.white,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onIncrement,
            ),
          ],
        ),
      );
    }

    final price = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '₹${scheduleProduct.price.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          TextSpan(
            text: '/${product.unit}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    final farmer = productWithSchedule.farmerName != null
        ? Row(
            children: [
              const Icon(
                Icons.agriculture_outlined,
                size: 13,
                color: AppColors.primary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  productWithSchedule.farmerName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          )
        : null;

    final name = Text(
      product.displayName,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 14,
        height: 1.3,
        color: AppColors.textPrimary,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );

    Widget image(double width, double height, int cacheSize) {
      return Container(
        width: width,
        height: height,
        color: AppColors.neutralSoft,
        child: CachedNetworkImage(
          imageUrl: product.imageUrl,
          fit: BoxFit.cover,
          memCacheWidth: cacheSize,
          memCacheHeight: cacheSize,
          maxWidthDiskCache: cacheSize < 200 ? 200 : cacheSize,
          maxHeightDiskCache: cacheSize < 200 ? 200 : cacheSize,
          placeholder: (context, url) => const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          errorWidget: (context, url, error) => const Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.textMuted,
          ),
        ),
      );
    }

    // Compact list tile (phones)
    if (isMobile) {
      return Row(
        children: [
          ClipRRect(
            borderRadius: AppRadius.mdAll,
            child: image(64, 64, 128),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                name,
                if (farmer != null) ...[
                  const SizedBox(height: 2),
                  farmer,
                ],
                const SizedBox(height: 4),
                price,
              ],
            ),
          ),
          const SizedBox(width: 8),
          action,
        ],
      );
    }

    // Product card (tablet / desktop grid)
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: inCart ? AppColors.primary.withValues(alpha: 0.5) : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          image(double.infinity, imageHeight, 480),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  name,
                  if (farmer != null) ...[
                    const SizedBox(height: 4),
                    farmer,
                  ],
                  const Spacer(),
                  price,
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: action,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final authRepo = ref.read(authRepositoryProvider);
      await authRepo.logout();
      ref.invalidate(currentSessionProvider);
      if (context.mounted) {
        context.go(RouteNames.login);
      }
    }
  }

  // Get unique categories from products
  List<String> _getCategories(List<ProductWithSchedule> products) {
    final categories = products.map((p) => p.product.category).toSet().toList();
    categories.sort();
    return categories;
  }

  // Get unique farmers from products
  List<Map<String, String>> _getFarmers(List<ProductWithSchedule> products) {
    final farmersMap = <String, String>{};
    for (var p in products) {
      if (p.farmerId != null && p.farmerName != null) {
        farmersMap[p.farmerId!] = p.farmerName!;
      }
    }
    final farmers =
        farmersMap.entries.map((e) => {'id': e.key, 'name': e.value}).toList();
    farmers.sort((a, b) => a['name']!.compareTo(b['name']!));
    return farmers;
  }

  // Build category filter chip
  Widget _buildCategoryChip(String category) {
    final isSelected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AppFilterChip(
        label: category,
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            _selectedCategory = category;
          });
        },
      ),
    );
  }

  // Build farmer filter chip
  Widget _buildFarmerChip(String? farmerId, String farmerName) {
    final isSelected = _selectedFarmer == farmerId;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AppFilterChip(
        label: farmerName,
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            _selectedFarmer = farmerId;
          });
        },
      ),
    );
  }
}

// Animated Empty State Widget
class _AnimatedEmptyState extends StatefulWidget {
  const _AnimatedEmptyState();

  @override
  State<_AnimatedEmptyState> createState() => _AnimatedEmptyStateState();
}

class _AnimatedEmptyStateState extends State<_AnimatedEmptyState>
    with TickerProviderStateMixin {
  late AnimationController _bounceController;
  late AnimationController _rotateController;
  late AnimationController _fadeController;
  late Animation<double> _bounceAnimation;
  late Animation<double> _rotateAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    // Bounce animation for main icon
    _bounceController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _bounceAnimation = Tween<double>(begin: -8, end: 8).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );

    // Rotate animation for decorative elements
    _rotateController = AnimationController(
      duration: const Duration(seconds: 6),
      vsync: this,
    )..repeat();

    _rotateAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _rotateController, curve: Curves.linear),
    );

    // Fade animation for text
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _fadeAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _bounceController.dispose();
    _rotateController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 32,
        vertical: isMobile ? 24 : 32,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AppSurface(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 20 : 40,
              vertical: isMobile ? 28 : 40,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Animated illustration with floating produce icons
                SizedBox(
                  height: isMobile ? 170 : 200,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Background circle
                      Container(
                        width: isMobile ? 140 : 160,
                        height: isMobile ? 140 : 160,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primarySubtle,
                        ),
                      ),

                      // Rotating decorative elements
                      ...List.generate(6, (index) {
                        final angle = (index * 60.0) * 3.14159 / 180;
                        final radius = isMobile ? 70.0 : 84.0;

                        return AnimatedBuilder(
                          animation: _rotateAnimation,
                          builder: (context, child) {
                            final rotatedAngle = angle +
                                (_rotateAnimation.value * 2 * 3.14159);
                            final x = radius * cos(rotatedAngle);
                            final y = radius * sin(rotatedAngle);

                            return Transform.translate(
                              offset: Offset(x, y),
                              child: _buildFloatingIcon(index),
                            );
                          },
                        );
                      }),

                      // Center bouncing basket icon
                      AnimatedBuilder(
                        animation: _bounceAnimation,
                        builder: (context, child) {
                          return Transform.translate(
                            offset: Offset(0, _bounceAnimation.value),
                            child: Container(
                              padding: EdgeInsets.all(isMobile ? 16 : 20),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primarySoft,
                                ),
                                boxShadow: AppShadows.md,
                              ),
                              child: Icon(
                                Icons.shopping_basket_outlined,
                                size: isMobile ? 44 : 52,
                                color: AppColors.primary,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                SizedBox(height: isMobile ? 20 : 28),

                // Title
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Text(
                    'No Fresh Deliveries Yet',
                    textAlign: TextAlign.center,
                    style: (isMobile
                            ? theme.textTheme.titleLarge
                            : theme.textTheme.headlineSmall)
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),

                const SizedBox(height: AppSpacing.sm),

                // Subtitle
                Text(
                  'Our farmers are preparing fresh organic produce for you',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Feature pills
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    _buildFeatureCard(
                      icon: Icons.eco_outlined,
                      title: '100% Organic',
                      tone: AppTone.success,
                    ),
                    _buildFeatureCard(
                      icon: Icons.agriculture_outlined,
                      title: 'Farm Fresh',
                      tone: AppTone.accent,
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.xl),

                // Call to action
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySubtle,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(color: AppColors.primarySoft),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.schedule,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          'New schedules will appear here soon!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryHover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingIcon(int index) {
    const icons = [
      Icons.apple,
      Icons.eco,
      Icons.local_florist,
      Icons.grass,
      Icons.spa,
      Icons.energy_savings_leaf,
    ];

    const colors = [
      AppColors.error,
      AppColors.success,
      AppColors.accent,
      AppColors.primary,
      AppColors.warning,
      AppColors.success,
    ];

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      child: Icon(
        icons[index],
        size: 18,
        color: colors[index],
      ),
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required AppTone tone,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tone.foreground, size: 18),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: tone.foreground,
            ),
          ),
        ],
      ),
    );
  }
}

// Helper function for cos
double cos(double radians) => math.cos(radians);

// Helper function for sin
double sin(double radians) => math.sin(radians);
