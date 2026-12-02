import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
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

  void _showMobileCartOld() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(child: _buildCartSummary(scrollController)),
            ],
          ),
        ),
      ),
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

  @override
  Widget build(BuildContext context) {
    final customerAsync = ref.watch(currentCustomerProvider);
    final schedulesAsync = ref.watch(activeSchedulesProvider);
    final productsAsync = ref.watch(availableProductsProvider);
    final cartCount = ref.watch(cartCountProvider);

    return Scaffold(
      backgroundColor: Colors.white,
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

              return Stack(
                children: [
                  CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      // Modern App Bar with Hero Section
                      SliverAppBar(
                        expandedHeight: isMobile
                            ? 260
                            : constraints.maxWidth < 900
                                ? 300
                                : 340,
                        floating: false,
                        pinned: true,
                        elevation: _showAppBarShadow ? 4 : 0,
                        backgroundColor: Colors.white,
                        flexibleSpace: FlexibleSpaceBar(
                          background: Stack(
                            children: [
                              // Background color
                              Positioned.fill(
                                child: Container(
                                  color: const Color(0xFFF5F5DC),
                                ),
                              ),
                              // Background image - use fitWidth to show full image without cropping
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: Image.asset(
                                  'assets/images/f2c_hero_desktop.png',
                                  fit: BoxFit.fitWidth,
                                  errorBuilder: (context, error, stackTrace) {
                                    // Fallback to gradient if image fails to load
                                    return Container(
                                      height: 300,
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Color(0xFFF5F5DC),
                                            Color(0xFFE8F5E9),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              // Top gradient overlay for better icon contrast (lighter & smaller)
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 70,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withOpacity(0.35),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Bottom gradient overlay for text readability (lighter & smaller)
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: 120,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withOpacity(0.55),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Content
                              SafeArea(
                                child: Padding(
                                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      // User greeting with avatar
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color:
                                                  Colors.white.withOpacity(0.2),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.person,
                                              color: Colors.white,
                                              size: 24,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  _getGreeting(),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    shadows: [
                                                      Shadow(
                                                        offset: Offset(0, 1),
                                                        blurRadius: 3,
                                                        color: Colors.black45,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  customer.name,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.bold,
                                                    shadows: [
                                                      Shadow(
                                                        offset: Offset(0, 1),
                                                        blurRadius: 3,
                                                        color: Colors.black45,
                                                      ),
                                                    ],
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      // Tagline
                                      const Text(
                                        'Fresh organic food, directly from our farmers\nat lower prices.',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          height: 1.4,
                                          fontWeight: FontWeight.w500,
                                          shadows: [
                                            Shadow(
                                              offset: Offset(0, 1),
                                              blurRadius: 3,
                                              color: Colors.black45,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      // Delivery location
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.location_on,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Delivering to',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    shadows: [
                                                      Shadow(
                                                        offset: Offset(0, 1),
                                                        blurRadius: 3,
                                                        color: Colors.black45,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  customer.apartmentName,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                    shadows: [
                                                      Shadow(
                                                        offset: Offset(0, 1),
                                                        blurRadius: 3,
                                                        color: Colors.black45,
                                                      ),
                                                    ],
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.keyboard_arrow_down,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          // Orders button (desktop)
                          if (!isMobile)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          const OrderHistoryPageNew()),
                                );
                              },
                              icon: const Icon(Icons.receipt_long,
                                  color: Colors.white, size: 20),
                              label: const Text(
                                'Orders',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          // Orders button (mobile)
                          if (isMobile)
                            IconButton(
                              icon: const Icon(Icons.receipt_long,
                                  color: Colors.white, size: 24),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          const OrderHistoryPageNew()),
                                );
                              },
                            ),
                          // Cart button
                          IconButton(
                            icon: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                const Icon(Icons.shopping_bag_outlined,
                                    color: Colors.white, size: 26),
                                if (cartCount > 0)
                                  Positioned(
                                    right: -4,
                                    top: -4,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      constraints: const BoxConstraints(
                                        minWidth: 18,
                                        minHeight: 18,
                                      ),
                                      child: Text(
                                        '$cartCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => const CartPage()),
                              );
                            },
                          ),
                          // Menu button (mobile) or Logout (desktop)
                          if (isMobile)
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert,
                                  color: Colors.white),
                              onSelected: (value) {
                                switch (value) {
                                  case 'cart':
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (context) =>
                                              const CartPage()),
                                    );
                                    break;
                                  case 'logout':
                                    _handleLogout();
                                    break;
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'cart',
                                  child: Row(
                                    children: [
                                      Icon(Icons.shopping_bag),
                                      SizedBox(width: 12),
                                      Text('Cart'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'logout',
                                  child: Row(
                                    children: [
                                      Icon(Icons.logout, color: Colors.red),
                                      SizedBox(width: 12),
                                      Text('Logout',
                                          style: TextStyle(color: Colors.red)),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            IconButton(
                              icon: const Icon(Icons.logout,
                                  color: Colors.white, size: 24),
                              onPressed: _handleLogout,
                            ),
                          const SizedBox(width: 8),
                        ],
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
                  ),

                  // Floating Cart Button (Mobile)
                  if (isMobile && cartCount > 0)
                    Positioned(
                      bottom: 16,
                      left: 16,
                      right: 16,
                      child: Material(
                        elevation: 8,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: _showMobileCart,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF00C853), Color(0xFF00E676)],
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$cartCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'View Cart',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '₹${ref.read(cartTotalProvider).toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward,
                                    color: Colors.white, size: 20),
                              ],
                            ),
                          ),
                        ),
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

  Widget _buildProductList(
      List<ProductWithSchedule> products, double screenWidth) {
    final isMobile = _isMobile(screenWidth);
    final schedulesAsync = ref.watch(activeSchedulesProvider);

    return schedulesAsync.when(
      data: (schedules) {
        if (schedules.isEmpty) {
          return const _AnimatedEmptyState();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                  isMobile ? 16 : 24, 0, isMobile ? 16 : 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00C853).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.local_grocery_store,
                      color: Color(0xFF00C853),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Available Schedules',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
              child: TextField(
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.toLowerCase();
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search products...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
            ),

            const SizedBox(height: 16),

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

                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category Filter
                      const Text(
                        'Category',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildCategoryChip('All'),
                              ..._getCategories(filteredProducts).map(
                                  (category) => _buildCategoryChip(category)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Farmer Filter
                      const Text(
                        'Farmer',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFarmerChip(null, 'All Farmers'),
                              ..._getFarmers(filteredProducts).map((farmer) =>
                                  _buildFarmerChip(
                                      farmer['id']!, farmer['name']!)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            // Schedule Accordions
            Padding(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: schedules.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return _buildScheduleAccordion(
                      schedules[index], products, isMobile);
                },
              ),
            ),

            // Footer with version
            const SizedBox(height: 32),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      'F2C - Farm2Community',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Version 1.0.0',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '© 2024 F2C. All rights reserved.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[400],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SizedBox(height: isMobile ? 100 : 48),
          ],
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

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isPastCutoff ? Colors.red.shade300 : Colors.grey.shade200,
          width: isPastCutoff ? 2 : 1,
        ),
      ),
      child: ExpansionTile(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isPastCutoff
                    ? Colors.red.shade50
                    : const Color(0xFF00C853).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isPastCutoff ? Icons.lock_clock : Icons.calendar_today,
                color: isPastCutoff ? Colors.red : const Color(0xFF00C853),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          schedule.scheduleName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (isPastCutoff)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade300),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock,
                                  size: 12, color: Colors.red.shade700),
                              const SizedBox(width: 4),
                              Text(
                                'CUTOFF PASSED',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!isPastCutoff)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.timer,
                                size: 14, color: Colors.green[700]),
                            const SizedBox(width: 4),
                            Text(
                              timeRemaining,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green[700],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shopping_bag,
                            size: 14,
                            color: isPastCutoff
                                ? Colors.red[700]
                                : Colors.orange[700],
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Order by: ${DateFormat('EEE, dd MMM').format(_getLastOrderingDate(schedule))} at ${schedule.endTime}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isPastCutoff
                                    ? Colors.red[700]
                                    : Colors.orange[700],
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.access_time,
                              size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text(
                            '${schedule.startTime} - ${schedule.endTime}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on,
                              size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              schedule.hubName,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${filteredProducts.length} items',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.blue[700],
                ),
              ),
            ),
          ],
        ),
        children: [
          // Delivery Information
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: Colors.green[50],
              border: Border(
                bottom: BorderSide(color: Colors.grey[200]!),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.local_shipping,
                        size: 16, color: Colors.green[700]),
                    const SizedBox(width: 8),
                    Text(
                      'Delivery Information',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.green[700],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.calendar_today,
                        size: 14, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text(
                      _getDeliveryDateDisplay(schedule),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                    ),
                  ],
                ),
                if (schedule.deliveryStartTime != null &&
                    schedule.deliveryEndTime != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(Icons.access_time,
                            size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Text(
                          '${schedule.deliveryStartTime} - ${schedule.deliveryEndTime}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(Icons.access_time,
                            size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Text(
                          '${schedule.startTime} - ${schedule.endTime}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (filteredProducts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(
                child: Text(
                  'No products available',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredProducts.length,
                separatorBuilder: (context, index) => const Divider(height: 16),
                itemBuilder: (context, index) {
                  return _buildScheduleProductItem(
                      filteredProducts[index], schedule, isMobile);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScheduleProductItem(ProductWithSchedule productWithSchedule,
      OperationalScheduleModel schedule, bool isMobile) {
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

    return Row(
      children: [
        // Product Image
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: isMobile ? 60 : 80,
            height: isMobile ? 60 : 80,
            color: Colors.grey[100],
            child: CachedNetworkImage(
              imageUrl: product.imageUrl,
              fit: BoxFit.cover,
              memCacheWidth: isMobile ? 120 : 160, // 2x for retina displays
              memCacheHeight: isMobile ? 120 : 160,
              maxWidthDiskCache: 200,
              maxHeightDiskCache: 200,
              placeholder: (context, url) => const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              errorWidget: (context, url, error) => Icon(
                Icons.image_not_supported,
                color: Colors.grey[400],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Product Details
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.displayName,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    '₹${scheduleProduct.price.toStringAsFixed(0)}/${product.unit}',
                    style: const TextStyle(
                      color: Color(0xFF00C853),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  if (productWithSchedule.farmerName != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        productWithSchedule.farmerName!,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.blue[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        // Add to Cart Button
        if (isPastCutoff)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock, size: 16, color: Colors.red.shade700),
                const SizedBox(width: 6),
                Text(
                  'Cutoff Passed',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ),
          )
        else if (!inCart)
          ElevatedButton(
            onPressed: () {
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
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00C853),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Add', style: TextStyle(fontSize: 12)),
          )
        else
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                color: Colors.red,
                onPressed: () {
                  try {
                    ref
                        .read(scheduleCartsProvider.notifier)
                        .decrementQuantity(schedule.id, product.id);
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text(e.toString().replaceAll('Exception: ', '')),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
              ),
              Text(
                _formatQuantity(quantity, product.unit),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                color: const Color(0xFF00C853),
                onPressed: () {
                  try {
                    ref
                        .read(scheduleCartsProvider.notifier)
                        .incrementQuantity(schedule.id, product.id);
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text(e.toString().replaceAll('Exception: ', '')),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
      ],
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

  Widget _buildCartSummary([ScrollController? scrollController]) {
    // This method is kept for backward compatibility with old modal bottom sheet
    // New implementation uses CartPage instead
    final cartCount = ref.watch(cartCountProvider);

    if (cartCount == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_cart_outlined,
                size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'Your cart is empty',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add items to get started',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    // Show message to navigate to cart page
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_cart, size: 80, color: Colors.green[700]),
            const SizedBox(height: 16),
            Text(
              'You have $cartCount item${cartCount > 1 ? 's' : ''} in cart',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap "View Cart" to see your items',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context); // Close modal if open
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CartPage()),
                );
              },
              icon: const Icon(Icons.shopping_cart),
              label: const Text('View Cart'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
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

  // Build feature card
  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: color,
            size: 24,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: Colors.black87,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 10,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // Build category filter chip
  Widget _buildCategoryChip(String category) {
    final isSelected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(category),
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            _selectedCategory = category;
          });
        },
        selectedColor: const Color(0xFF00C853).withOpacity(0.2),
        checkmarkColor: const Color(0xFF00C853),
        backgroundColor: Colors.grey[100],
        labelStyle: TextStyle(
          color: isSelected ? const Color(0xFF00C853) : Colors.black87,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    );
  }

  // Build farmer filter chip
  Widget _buildFarmerChip(String? farmerId, String farmerName) {
    final isSelected = _selectedFarmer == farmerId;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(farmerName),
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            _selectedFarmer = farmerId;
          });
        },
        selectedColor: const Color(0xFF00C853).withOpacity(0.2),
        checkmarkColor: const Color(0xFF00C853),
        backgroundColor: Colors.grey[100],
        labelStyle: TextStyle(
          color: isSelected ? const Color(0xFF00C853) : Colors.black87,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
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

    _bounceAnimation = Tween<double>(begin: -10, end: 10).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );

    // Rotate animation for decorative elements
    _rotateController = AnimationController(
      duration: const Duration(seconds: 4),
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

    _fadeAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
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
    final isTablet = MediaQuery.of(context).size.width >= 600 &&
        MediaQuery.of(context).size.width < 1024;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile
                    ? 24
                    : isTablet
                        ? 48
                        : 64,
                vertical: isMobile ? 32 : 48,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated illustration with floating vegetables
                  SizedBox(
                    height: isMobile
                        ? 200
                        : isTablet
                            ? 250
                            : 300,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Background circle with gradient
                        Container(
                          width: isMobile
                              ? 180
                              : isTablet
                                  ? 220
                                  : 260,
                          height: isMobile
                              ? 180
                              : isTablet
                                  ? 220
                                  : 260,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.green[50]!,
                                Colors.orange[50]!,
                              ],
                            ),
                          ),
                        ),

                        // Rotating decorative elements (vegetables)
                        ...List.generate(6, (index) {
                          final angle = (index * 60.0) * 3.14159 / 180;
                          final radius = isMobile
                              ? 100.0
                              : isTablet
                                  ? 120.0
                                  : 140.0;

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
                                padding: EdgeInsets.all(isMobile ? 20 : 24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.green.withOpacity(0.2),
                                      blurRadius: 20,
                                      spreadRadius: 5,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.shopping_basket,
                                  size: isMobile
                                      ? 60
                                      : isTablet
                                          ? 70
                                          : 80,
                                  color: Colors.green[600],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: isMobile ? 32 : 40),

                  // Animated title
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Text(
                      'No Fresh Deliveries Yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isMobile
                            ? 24
                            : isTablet
                                ? 28
                                : 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  SizedBox(height: isMobile ? 12 : 16),

                  // Subtitle
                  Text(
                    'Our farmers are preparing fresh organic produce for you',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isMobile ? 14 : 16,
                      color: Colors.grey[600],
                      height: 1.5,
                    ),
                  ),

                  SizedBox(height: isMobile ? 24 : 32),

                  // Feature cards
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: isMobile ? 12 : 16,
                    runSpacing: isMobile ? 12 : 16,
                    children: [
                      _buildFeatureCard(
                        icon: Icons.eco,
                        title: '100% Organic',
                        color: Colors.green,
                        isMobile: isMobile,
                      ),
                      _buildFeatureCard(
                        icon: Icons.agriculture,
                        title: 'Farm Fresh',
                        color: Colors.orange,
                        isMobile: isMobile,
                      ),
                    ],
                  ),

                  SizedBox(height: isMobile ? 24 : 32),

                  // Call to action
                  Container(
                    padding: EdgeInsets.all(isMobile ? 16 : 20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.green[50]!,
                          Colors.green[100]!,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.green[200]!,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule,
                          color: Colors.green[700],
                          size: isMobile ? 20 : 24,
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        Flexible(
                          child: Text(
                            'New schedules will appear here soon!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: isMobile ? 13 : 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[800],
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
        );
      },
    );
  }

  Widget _buildFloatingIcon(int index) {
    final icons = [
      Icons.apple,
      Icons.eco,
      Icons.local_florist,
      Icons.grass,
      Icons.spa,
      Icons.energy_savings_leaf,
    ];

    final colors = [
      Colors.red[400]!,
      Colors.green[400]!,
      Colors.pink[400]!,
      Colors.lime[400]!,
      Colors.teal[400]!,
      Colors.lightGreen[400]!,
    ];

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: colors[index].withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Icon(
        icons[index],
        size: 24,
        color: colors[index],
      ),
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required Color color,
    required bool isMobile,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 20,
        vertical: isMobile ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: isMobile ? 20 : 24),
          SizedBox(width: isMobile ? 6 : 8),
          Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 12 : 14,
              fontWeight: FontWeight.w600,
              color: Color.lerp(color, Colors.black, 0.3),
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
