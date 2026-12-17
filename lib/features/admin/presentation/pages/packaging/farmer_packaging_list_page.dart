import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'dart:html' as html;

enum DateFilterType {
  thisWeek,
  thisMonth,
  thisQuarter,
  fiscalYear,
  calendarYear,
  custom,
}

class FarmerPackagingListPage extends ConsumerStatefulWidget {
  const FarmerPackagingListPage({super.key});

  @override
  ConsumerState<FarmerPackagingListPage> createState() =>
      _FarmerPackagingListPageState();
}

class _FarmerPackagingListPageState
    extends ConsumerState<FarmerPackagingListPage> {
  String _selectedDateFilter = 'This Week';
  DateFilterType _dateFilterType = DateFilterType.thisWeek;
  DateTime? _startDate;
  DateTime? _endDate;
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  // Format quantity for display
  String _formatQuantity(double quantity, String unit) {
    final unitLower = unit.toLowerCase();

    // Parse unit to get base quantity (e.g., "50g" -> 50)
    final numericMatch =
        RegExp(r'^(\d+(?:\.\d+)?)\s*([a-z]+)$').firstMatch(unitLower);

    // For gram-based units (e.g., 50g, 100g, 250g)
    if (numericMatch != null) {
      final baseQuantity = double.parse(numericMatch.group(1)!);
      final baseUnit = numericMatch.group(2)!;

      if (baseUnit == 'g' || baseUnit == 'gram' || baseUnit == 'grams') {
        final totalGrams = (quantity * baseQuantity).toInt();
        return '${totalGrams}g';
      }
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

    // For discrete units (piece, box, etc.), show whole numbers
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
    if (discreteUnits.contains(unitLower)) {
      return '${quantity.toInt()}';
    }

    // Default: show quantity with unit
    return '${quantity.toStringAsFixed(2)} $unit';
  }

  @override
  void initState() {
    super.initState();
    _applyDateFilter('This Week');
  }

  void _applyDateFilter(String filter) {
    final now = DateTime.now();
    setState(() {
      _selectedDateFilter = filter;

      switch (filter) {
        case 'This Week':
          _dateFilterType = DateFilterType.thisWeek;
          _startDate = now.subtract(Duration(days: now.weekday - 1));
          _endDate = now.add(Duration(days: 7 - now.weekday));
          break;
        case 'This Month':
          _dateFilterType = DateFilterType.thisMonth;
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = DateTime(now.year, now.month + 1, 0);
          break;
        case 'This Quarter':
          _dateFilterType = DateFilterType.thisQuarter;
          final quarter = ((now.month - 1) ~/ 3) + 1;
          final startMonth = (quarter - 1) * 3 + 1;
          _startDate = DateTime(now.year, startMonth, 1);
          _endDate = DateTime(now.year, startMonth + 3, 0);
          break;
        case 'Fiscal Year':
          _dateFilterType = DateFilterType.fiscalYear;
          // Assuming fiscal year starts in April
          if (now.month >= 4) {
            _startDate = DateTime(now.year, 4, 1);
            _endDate = DateTime(now.year + 1, 3, 31);
          } else {
            _startDate = DateTime(now.year - 1, 4, 1);
            _endDate = DateTime(now.year, 3, 31);
          }
          break;
        case 'Calendar Year':
          _dateFilterType = DateFilterType.calendarYear;
          _startDate = DateTime(now.year, 1, 1);
          _endDate = DateTime(now.year, 12, 31);
          break;
        case 'Custom':
          _dateFilterType = DateFilterType.custom;
          // Will be set by date picker
          break;
      }
    });
  }

  Future<void> _showDateRangePicker() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(
        start: _startDate ?? DateTime.now(),
        end: _endDate ?? DateTime.now(),
      ),
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
        _selectedDateFilter = 'Custom';
        _dateFilterType = DateFilterType.custom;
      });
    }
  }

  Future<void> _exportToCSV() async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preparing CSV files...'),
          duration: Duration(seconds: 2),
        ),
      );

      // Fetch only confirmed orders (before packaging starts)
      final snapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('isDeleted', isEqualTo: false)
          .where('status', isEqualTo: 'confirmed')
          .get();

      final orders = snapshot.docs
          .map((doc) => OrderModel.fromFirestore(doc))
          .where((order) {
        if (_startDate == null || _endDate == null) return true;
        final deliveryDate = order.deliveryDate ?? order.createdAt;
        final dateOnly =
            DateTime(deliveryDate.year, deliveryDate.month, deliveryDate.day);
        final start =
            DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
        final end = DateTime(
            _endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);
        return dateOnly.isAfter(start.subtract(const Duration(days: 1))) &&
            dateOnly.isBefore(end.add(const Duration(days: 1)));
      }).toList();

      if (orders.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('No orders found for the selected date range')),
        );
        return;
      }

      // Order items only carry the product's display name (stored under
      // `productName`). Look up each product's raw/internal name by id so
      // the export can show both names side by side.
      final productsSnapshot =
          await FirebaseFirestore.instance.collection('products').get();
      final Map<String, String> rawProductNameById = {
        for (final doc in productsSnapshot.docs)
          doc.id: (doc.data()['name'] as String? ?? ''),
      };
      final Map<String, String> catalogueDisplayNameById = {
        for (final doc in productsSnapshot.docs)
          doc.id: (doc.data()['displayName'] as String? ?? ''),
      };

      // Group orders by farmer and schedule
      final Map<String, Map<String, Set<String>>> farmerScheduleOrders = {};

      for (final order in orders) {
        for (final item in order.items) {
          final farmerId = item.farmerId ?? 'unknown';
          // Use scheduleId if available, otherwise use scheduleName + deliveryDate as key
          final scheduleKey = order.scheduleId ??
              '${order.scheduleName ?? "No Schedule"}_${DateFormat('yyyy-MM-dd').format(order.deliveryDate ?? order.createdAt)}';

          if (!farmerScheduleOrders.containsKey(farmerId)) {
            farmerScheduleOrders[farmerId] = {};
          }
          if (!farmerScheduleOrders[farmerId]!.containsKey(scheduleKey)) {
            farmerScheduleOrders[farmerId]![scheduleKey] = {};
          }
          farmerScheduleOrders[farmerId]![scheduleKey]!.add(order.id);
        }
      }

      // Build CSV content
      final StringBuffer csvBuffer = StringBuffer();

      // Add BOM for Excel compatibility
      csvBuffer.write('\uFEFF');

      // CSV Header
      csvBuffer.writeln(
          'Farmer Name,Farmer Location,Delivery Date,Schedule Name,Product Name,Product Display Name,Product Category,Unit Quantity,Unit,Total Quantity,Total Orders,Total Items');

      // Process each farmer
      for (final farmerId in farmerScheduleOrders.keys) {
        // Fetch farmer details
        final farmerDoc = await FirebaseFirestore.instance
            .collection('farmers')
            .doc(farmerId)
            .get();
        final farmerName = farmerDoc.data()?['name'] ?? 'Unknown Farmer';
        final farmerLocation = farmerDoc.data()?['location'] ?? '';

        // Process each schedule for this farmer
        for (final scheduleKey in farmerScheduleOrders[farmerId]!.keys) {
          final orderIds = farmerScheduleOrders[farmerId]![scheduleKey]!;

          // Get schedule details from first order
          final firstOrder = orders.firstWhere((o) => o.id == orderIds.first);
          final scheduleName = firstOrder.scheduleName ?? 'Unknown Schedule';
          final deliveryDate = firstOrder.deliveryDate ?? firstOrder.createdAt;
          final deliveryDateStr = DateFormat('dd/MM/yyyy').format(deliveryDate);

          // Count unique orders for this farmer in this schedule
          final orderCount = orderIds.length;

          // Aggregate products for this farmer in this schedule
          // NOTE: This report uses ORIGINAL ORDERED quantities from confirmed orders
          // Packaging variations (actual weights/quantities) do NOT affect this report
          final Map<String, double> productQuantities = {};
          final Map<String, String> productUnits = {};
          final Map<String, String> productNames = {};
          final Map<String, String> productCategories = {};
          final Map<String, String> productIds = {};

          // Process only orders for this schedule
          for (final orderId in orderIds) {
            final order = orders.firstWhere((o) => o.id == orderId);

            // Only process items from this specific farmer
            // Using item.quantity (original ordered quantity, not actual packaging quantity)
            for (final item in order.items) {
              if (item.farmerId == farmerId) {
                final key =
                    '${item.productId}_${item.unit}_${item.productCategory}';
                if (!productQuantities.containsKey(key)) {
                  productQuantities[key] = 0;
                  productUnits[key] = item.unit;
                  productNames[key] = item.productName;
                  productCategories[key] = item.productCategory;
                  productIds[key] = item.productId;
                }
                // Add original ordered quantity (not affected by packaging variations)
                productQuantities[key] =
                    (productQuantities[key] ?? 0) + item.quantity;
              }
            }
          }

          final itemCount = productQuantities.length;

          // Write each product as a row
          for (final productKey in productQuantities.keys) {
            final snapshotName = productNames[productKey] ?? '';
            final catalogueDisplayName =
                catalogueDisplayNameById[productIds[productKey]];
            final productDisplayName =
                (catalogueDisplayName?.isNotEmpty ?? false)
                    ? catalogueDisplayName!
                    : snapshotName;
            final productName = rawProductNameById[productIds[productKey]] ??
                productDisplayName;
            final productCategory = productCategories[productKey] ?? '';
            final aggregatedQuantity = productQuantities[productKey] ?? 0;
            final unit = productUnits[productKey] ?? '';

            // Unit Quantity: aggregated quantity value
            // Total Quantity: formatted quantity (e.g., "150g", "1.5 kg")
            final unitQuantity = aggregatedQuantity;
            final totalQuantity = _formatQuantity(aggregatedQuantity, unit);

            csvBuffer.writeln(
                '"$farmerName","$farmerLocation","$deliveryDateStr","$scheduleName","$productName","$productDisplayName","$productCategory",$unitQuantity,"$unit","$totalQuantity",$orderCount,$itemCount');
          }
        }
      }

      // Create and download Schedule Details CSV file
      final scheduleDetailsCSV = csvBuffer.toString();

      final blob1 = html.Blob([scheduleDetailsCSV], 'text/csv;charset=utf-8');
      final url1 = html.Url.createObjectUrlFromBlob(blob1);
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final anchor1 = html.AnchorElement(href: url1)
        ..setAttribute('download', 'packaging_schedule_details_$timestamp.csv')
        ..click();
      html.Url.revokeObjectUrl(url1);

      // Now create Delivery Date Summary CSV
      await Future.delayed(
          const Duration(milliseconds: 500)); // Small delay between downloads

      final StringBuffer summaryBuffer = StringBuffer();
      summaryBuffer.write('\uFEFF'); // BOM
      summaryBuffer.writeln(
          'Farmer Name,Farmer Location,Delivery Date,Schedules,Product Name,Product Display Name,Product Category,Unit Quantity,Unit,Total Quantity,Total Orders,Total Items');

      // Group by farmer and delivery date
      final Map<String, Map<String, Map<String, dynamic>>> farmerDateSummary =
          {};

      for (final farmerId in farmerScheduleOrders.keys) {
        final farmerDoc = await FirebaseFirestore.instance
            .collection('farmers')
            .doc(farmerId)
            .get();
        final farmerName = farmerDoc.data()?['name'] ?? 'Unknown Farmer';
        final farmerLocation = farmerDoc.data()?['location'] ?? '';

        for (final scheduleKey in farmerScheduleOrders[farmerId]!.keys) {
          final orderIds = farmerScheduleOrders[farmerId]![scheduleKey]!;
          final firstOrder = orders.firstWhere((o) => o.id == orderIds.first);
          final deliveryDate = firstOrder.deliveryDate ?? firstOrder.createdAt;
          final dateKey =
              '${deliveryDate.year}-${deliveryDate.month}-${deliveryDate.day}';
          final scheduleName = firstOrder.scheduleName ?? 'Unknown Schedule';

          if (!farmerDateSummary.containsKey(farmerId)) {
            farmerDateSummary[farmerId] = {};
          }
          if (!farmerDateSummary[farmerId]!.containsKey(dateKey)) {
            farmerDateSummary[farmerId]![dateKey] = {
              'farmerName': farmerName,
              'farmerLocation': farmerLocation,
              'deliveryDate': deliveryDate,
              'scheduleNames': <String>{},
              'orderIds': <String>{},
              'products': <String, double>{},
              'productUnits': <String, String>{},
              'productNames': <String, String>{},
              'productCategories': <String, String>{},
              'productIds': <String, String>{},
            };
          }

          // Add schedule name
          farmerDateSummary[farmerId]![dateKey]!['scheduleNames']
              .add(scheduleName);

          // Add order IDs
          for (final orderId in orderIds) {
            farmerDateSummary[farmerId]![dateKey]!['orderIds'].add(orderId);
          }

          // Aggregate products for this date
          for (final orderId in orderIds) {
            final order = orders.firstWhere((o) => o.id == orderId);
            for (final item in order.items) {
              if (item.farmerId == farmerId) {
                final key =
                    '${item.productId}_${item.unit}_${item.productCategory}';
                final products =
                    farmerDateSummary[farmerId]![dateKey]!['products']
                        as Map<String, double>;
                final productUnits =
                    farmerDateSummary[farmerId]![dateKey]!['productUnits']
                        as Map<String, String>;
                final productNames =
                    farmerDateSummary[farmerId]![dateKey]!['productNames']
                        as Map<String, String>;
                final productCategories =
                    farmerDateSummary[farmerId]![dateKey]!['productCategories']
                        as Map<String, String>;
                final productIds =
                    farmerDateSummary[farmerId]![dateKey]!['productIds']
                        as Map<String, String>;

                if (!products.containsKey(key)) {
                  products[key] = 0;
                  productUnits[key] = item.unit;
                  productNames[key] = item.productName;
                  productCategories[key] = item.productCategory;
                  productIds[key] = item.productId;
                }
                products[key] = (products[key] ?? 0) + item.quantity;
              }
            }
          }
        }
      }

      // Write summary CSV
      for (final farmerId in farmerDateSummary.keys) {
        for (final dateKey in farmerDateSummary[farmerId]!.keys) {
          final summary = farmerDateSummary[farmerId]![dateKey]!;
          final farmerName = summary['farmerName'];
          final farmerLocation = summary['farmerLocation'];
          final deliveryDate = summary['deliveryDate'] as DateTime;
          final deliveryDateStr = DateFormat('dd/MM/yyyy').format(deliveryDate);
          final scheduleNames =
              (summary['scheduleNames'] as Set<String>).join(', ');
          final orderIds = summary['orderIds'] as Set<String>;
          final products = summary['products'] as Map<String, double>;
          final productUnits = summary['productUnits'] as Map<String, String>;
          final productNames = summary['productNames'] as Map<String, String>;
          final productCategories =
              summary['productCategories'] as Map<String, String>;
          final productIds = summary['productIds'] as Map<String, String>;

          final totalOrders = orderIds.length;
          final totalItems = products.length;

          for (final productKey in products.keys) {
            final snapshotName = productNames[productKey] ?? '';
            final catalogueDisplayName =
                catalogueDisplayNameById[productIds[productKey]];
            final productDisplayName =
                (catalogueDisplayName?.isNotEmpty ?? false)
                    ? catalogueDisplayName!
                    : snapshotName;
            final productName = rawProductNameById[productIds[productKey]] ??
                productDisplayName;
            final productCategory = productCategories[productKey] ?? '';
            final aggregatedQuantity = products[productKey] ?? 0;
            final unit = productUnits[productKey] ?? '';

            // Unit Quantity: aggregated quantity value
            // Total Quantity: formatted quantity (e.g., "150g", "1.5 kg")
            final unitQuantity = aggregatedQuantity;
            final totalQuantity = _formatQuantity(aggregatedQuantity, unit);

            summaryBuffer.writeln(
                '"$farmerName","$farmerLocation","$deliveryDateStr","$scheduleNames","$productName","$productDisplayName","$productCategory",$unitQuantity,"$unit","$totalQuantity",$totalOrders,$totalItems');
          }
        }
      }

      // Download summary CSV
      final summaryCSV = summaryBuffer.toString();

      final blob2 = html.Blob([summaryCSV], 'text/csv;charset=utf-8');
      final url2 = html.Url.createObjectUrlFromBlob(blob2);
      final anchor2 = html.AnchorElement(href: url2)
        ..setAttribute('download', 'packaging_delivery_summary_$timestamp.csv')
        ..click();
      html.Url.revokeObjectUrl(url2);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('2 CSV files exported successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting CSV: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final padding = width < 600 ? 16.0 : (width < 1200 ? 24.0 : 32.0);

          // Header and filters scroll together with the farmer list, so
          // phones get the whole height for the list.
          return _buildFarmerPackagingList(
            padding: EdgeInsets.all(padding),
            header: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildPageHeader(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildFiltersRow(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Keeps content readable on very wide monitors.
  Widget _constrained(Widget child) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: ResponsiveBreakpoints.contentMaxWidth,
        ),
        child: child,
      ),
    );
  }

  Widget _buildPageHeader() {
    return AppPageHeader(
      title: 'Farmer Packaging List',
      subtitle:
          'Confirmed orders totalled per farmer, by delivery date and schedule.',
      breadcrumbs: const ['Dashboard', 'Packaging', 'Farmer Packaging List'],
      actions: [
        OutlinedButton.icon(
          onPressed: () => setState(() {}),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Refresh'),
        ),
        Tooltip(
          message: 'Export to CSV',
          child: ElevatedButton.icon(
            onPressed: _exportToCSV,
            icon: const Icon(Icons.download_outlined, size: 18),
            label: const Text('Export CSV'),
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersRow() {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          width: 240,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.borderStrong),
            borderRadius: AppRadius.mdAll,
            color: AppColors.surface,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 18,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: DropdownButton<String>(
                  value: _selectedDateFilter,
                  underline: const SizedBox(),
                  isDense: true,
                  isExpanded: true,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textPrimary,
                  ),
                  items: [
                    'This Week',
                    'This Month',
                    'This Quarter',
                    'Fiscal Year',
                    'Calendar Year',
                    'Custom',
                  ].map((filter) {
                    return DropdownMenuItem(
                      value: filter,
                      child: Text(
                        filter,
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value == 'Custom') {
                      _showDateRangePicker();
                    } else {
                      _applyDateFilter(value!);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        if (_selectedDateFilter == 'Custom' &&
            _startDate != null &&
            _endDate != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.35),
              ),
              borderRadius: AppRadius.mdAll,
              color: AppColors.primarySubtle,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.date_range_outlined,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${DateFormat('MMM dd, yyyy').format(_startDate!)} - ${DateFormat('MMM dd, yyyy').format(_endDate!)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildFarmerPackagingList({
    required EdgeInsets padding,
    required Widget header,
  }) {
    // Every state renders the same scrolling list with the header first, so
    // the filters stay in place while data loads. Items are built lazily.
    Widget page(int count, Widget Function(int index) itemBuilder) {
      return ListView.builder(
        padding: padding,
        itemCount: count + 1,
        itemBuilder: (context, index) =>
            _constrained(index == 0 ? header : itemBuilder(index - 1)),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .where('isDeleted', isEqualTo: false)
          .where('status', isEqualTo: 'confirmed')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return page(
            1,
            (_) => const AppSurface(child: AppLoadingState()),
          );
        }

        if (snapshot.hasError) {
          return page(
            1,
            (_) => AppSurface(
              child: AppErrorState(message: 'Error: ${snapshot.error}'),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return page(1, (_) => _buildEmptyState());
        }

        final orders = snapshot.data!.docs
            .map((doc) => OrderModel.fromFirestore(doc))
            .where((order) {
          if (_startDate == null || _endDate == null) return true;
          final deliveryDate = order.deliveryDate ?? order.createdAt;
          final dateOnly =
              DateTime(deliveryDate.year, deliveryDate.month, deliveryDate.day);
          final start =
              DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
          final end = DateTime(
              _endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59,);
          return dateOnly.isAfter(start.subtract(const Duration(days: 1))) &&
              dateOnly.isBefore(end.add(const Duration(days: 1)));
        }).toList();

        if (orders.isEmpty) {
          return page(1, (_) => _buildEmptyState());
        }

        // Group orders by farmer and schedule
        final Map<String, Map<String, Set<String>>> farmerScheduleOrders = {};

        for (final order in orders) {
          for (final item in order.items) {
            final farmerId = item.farmerId ?? 'unknown';
            // Use scheduleId if available, otherwise use scheduleName + deliveryDate as key
            final scheduleKey = order.scheduleId ??
                '${order.scheduleName ?? "No Schedule"}_${DateFormat('yyyy-MM-dd').format(order.deliveryDate ?? order.createdAt)}';

            if (!farmerScheduleOrders.containsKey(farmerId)) {
              farmerScheduleOrders[farmerId] = {};
            }
            if (!farmerScheduleOrders[farmerId]!.containsKey(scheduleKey)) {
              farmerScheduleOrders[farmerId]![scheduleKey] = {};
            }
            farmerScheduleOrders[farmerId]![scheduleKey]!.add(order.id);
          }
        }

        // Convert to map with actual orders for UI rendering
        final Map<String, Map<String, List<OrderModel>>> farmerScheduleMap = {};
        for (final farmerId in farmerScheduleOrders.keys) {
          farmerScheduleMap[farmerId] = {};
          for (final scheduleKey in farmerScheduleOrders[farmerId]!.keys) {
            final orderIds = farmerScheduleOrders[farmerId]![scheduleKey]!;
            farmerScheduleMap[farmerId]![scheduleKey] =
                orders.where((o) => orderIds.contains(o.id)).toList();
          }
        }

        return page(
          farmerScheduleMap.length,
          (index) {
            final farmerId = farmerScheduleMap.keys.elementAt(index);
            final scheduleMap = farmerScheduleMap[farmerId]!;

            return _buildFarmerCard(farmerId, scheduleMap);
          },
        );
      },
    );
  }

  Widget _buildFarmerCard(
      String farmerId, Map<String, List<OrderModel>> scheduleMap) {
    return FutureBuilder<DocumentSnapshot>(
      future:
          FirebaseFirestore.instance.collection('farmers').doc(farmerId).get(),
      builder: (context, farmerSnapshot) {
        final farmerName = farmerSnapshot.data?.get('name') ?? 'Unknown Farmer';
        final farmerLocation = farmerSnapshot.data?.get('location') ?? '';

        // Aggregate products per schedule
        final Map<String, Map<String, double>> scheduleProductQuantities = {};
        final Map<String, Map<String, String>> scheduleProductUnits = {};
        final Map<String, Map<String, String>> scheduleProductNames = {};
        final Map<String, Map<String, String>> scheduleProductCategories = {};
        final List<String> scheduleLabels = [];
        final Map<String, int> scheduleOrderCounts = {};
        final Map<String, int> scheduleItemCounts = {};
        final Map<String, DateTime> scheduleDeliveryDates = {};

        for (final scheduleKey in scheduleMap.keys) {
          final orders = scheduleMap[scheduleKey]!;

          // Get schedule name and delivery date from first order
          final firstOrder = orders.first;
          final scheduleName = firstOrder.scheduleName ?? 'Unknown Schedule';
          final deliveryDate = firstOrder.deliveryDate ?? firstOrder.createdAt;

          scheduleLabels.add(scheduleName);
          scheduleDeliveryDates[scheduleKey] = deliveryDate;

          // Count unique orders for this schedule
          final uniqueOrderIds = orders.map((o) => o.id).toSet();
          scheduleOrderCounts[scheduleKey] = uniqueOrderIds.length;

          // Initialize product maps for this schedule
          scheduleProductQuantities[scheduleKey] = {};
          scheduleProductUnits[scheduleKey] = {};
          scheduleProductNames[scheduleKey] = {};
          scheduleProductCategories[scheduleKey] = {};

          for (final order in orders) {
            // Only process items from this specific farmer
            // Using original ordered quantities (not affected by packaging variations)
            for (final item in order.items) {
              if (item.farmerId == farmerId) {
                final key =
                    '${item.productId}_${item.unit}_${item.productCategory}';
                if (!scheduleProductQuantities[scheduleKey]!.containsKey(key)) {
                  scheduleProductQuantities[scheduleKey]![key] = 0;
                  scheduleProductUnits[scheduleKey]![key] = item.unit;
                  scheduleProductNames[scheduleKey]![key] = item.productName;
                  scheduleProductCategories[scheduleKey]![key] =
                      item.productCategory;
                }
                // Add original ordered quantity
                scheduleProductQuantities[scheduleKey]![key] =
                    (scheduleProductQuantities[scheduleKey]![key] ?? 0) +
                        item.quantity;
              }
            }
          }

          // Count items (unique products) for this schedule
          scheduleItemCounts[scheduleKey] =
              scheduleProductQuantities[scheduleKey]!.length;
        }

        // Create delivery date summaries (aggregate all schedules by delivery date)
        final Map<String, List<String>> deliveryDateSchedules = {};
        final Map<String, Map<String, double>> deliveryDateProductQuantities =
            {};
        final Map<String, Map<String, String>> deliveryDateProductUnits = {};
        final Map<String, Map<String, String>> deliveryDateProductNames = {};
        final Map<String, int> deliveryDateTotalOrders = {};
        final Map<String, int> deliveryDateTotalItems = {};

        for (final scheduleKey in scheduleMap.keys) {
          final deliveryDate = scheduleDeliveryDates[scheduleKey];
          if (deliveryDate == null) continue;

          final dateKey =
              '${deliveryDate.year}-${deliveryDate.month}-${deliveryDate.day}';
          final scheduleName =
              scheduleLabels[scheduleMap.keys.toList().indexOf(scheduleKey)];

          // Track schedules for this date
          if (!deliveryDateSchedules.containsKey(dateKey)) {
            deliveryDateSchedules[dateKey] = [];
            deliveryDateProductQuantities[dateKey] = {};
            deliveryDateProductUnits[dateKey] = {};
            deliveryDateProductNames[dateKey] = {};
            deliveryDateTotalOrders[dateKey] = 0;
            deliveryDateTotalItems[dateKey] = 0;
          }
          deliveryDateSchedules[dateKey]!.add(scheduleName);

          // Aggregate products for this date
          final scheduleProducts = scheduleProductQuantities[scheduleKey] ?? {};
          for (final productKey in scheduleProducts.keys) {
            if (!deliveryDateProductQuantities[dateKey]!
                .containsKey(productKey)) {
              deliveryDateProductQuantities[dateKey]![productKey] = 0;
              deliveryDateProductUnits[dateKey]![productKey] =
                  scheduleProductUnits[scheduleKey]![productKey]!;
              deliveryDateProductNames[dateKey]![productKey] =
                  scheduleProductNames[scheduleKey]![productKey]!;
            }
            deliveryDateProductQuantities[dateKey]![productKey] =
                (deliveryDateProductQuantities[dateKey]![productKey] ?? 0) +
                    scheduleProducts[productKey]!;
          }

          // Sum orders and items
          deliveryDateTotalOrders[dateKey] =
              (deliveryDateTotalOrders[dateKey] ?? 0) +
                  (scheduleOrderCounts[scheduleKey] ?? 0);
        }

        // Calculate total items per date
        for (final dateKey in deliveryDateProductQuantities.keys) {
          deliveryDateTotalItems[dateKey] =
              deliveryDateProductQuantities[dateKey]!.length;
        }

        final theme = Theme.of(context);
        final sectionTitleStyle = theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        );

        // Delivery Date Summaries
        final Widget? deliverySummary = deliveryDateSchedules.isEmpty
            ? null
            : Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.primarySubtle,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(color: AppColors.primarySoft),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.summarize_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Delivery Date Summary',
                            style: sectionTitleStyle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ...deliveryDateSchedules.keys.map((dateKey) {
                      final parts = dateKey.split('-');
                      final date = DateTime(int.parse(parts[0]),
                          int.parse(parts[1]), int.parse(parts[2]),);
                      final schedules = deliveryDateSchedules[dateKey] ?? [];
                      final totalOrders = deliveryDateTotalOrders[dateKey] ?? 0;
                      final totalItems = deliveryDateTotalItems[dateKey] ?? 0;
                      final products =
                          deliveryDateProductQuantities[dateKey] ?? {};
                      final productUnits =
                          deliveryDateProductUnits[dateKey] ?? {};
                      final productNames =
                          deliveryDateProductNames[dateKey] ?? {};

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      DateFormat('MMM dd, yyyy').format(date),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                AppStatusBadge(
                                  label: '$totalOrders Orders',
                                  tone: AppTone.accent,
                                  dot: false,
                                ),
                                AppStatusBadge(
                                  label: '$totalItems Items',
                                  tone: AppTone.info,
                                  dot: false,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Schedules: ${schedules.join(', ')}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Divider(height: 1),
                            const SizedBox(height: 10),
                            const Text(
                              'Total Products:',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: AppColors.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...products.entries.map((entry) {
                              final productName =
                                  productNames[entry.key] ?? 'Unknown';
                              final unit = productUnits[entry.key] ?? '';
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 3),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        productName,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Text(
                                      _formatQuantity(entry.value, unit),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              );

        final scheduleDetails = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Schedule Details', style: sectionTitleStyle),
            const SizedBox(height: AppSpacing.md),
            ...scheduleMap.keys.map((scheduleKey) {
              final scheduleLabel = scheduleLabels[
                      scheduleMap.keys.toList().indexOf(scheduleKey)] ??
                  'Unknown Schedule';
              final deliveryDate = scheduleDeliveryDates[scheduleKey];
              final orderCount = scheduleOrderCounts[scheduleKey] ?? 0;
              final itemCount = scheduleItemCounts[scheduleKey] ?? 0;
              final productQuantities =
                  scheduleProductQuantities[scheduleKey] ?? {};
              final productUnits = scheduleProductUnits[scheduleKey] ?? {};
              final productNames = scheduleProductNames[scheduleKey] ?? {};
              final productCategories =
                  scheduleProductCategories[scheduleKey] ?? {};

              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.infoSoft,
                            borderRadius: AppRadius.smAll,
                          ),
                          child: const Icon(
                            Icons.schedule,
                            size: 16,
                            color: AppColors.info,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scheduleLabel,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (deliveryDate != null)
                                Text(
                                  'Delivery: ${DateFormat('MMM dd, yyyy').format(deliveryDate)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  AppStatusBadge(
                                    label: '$orderCount Orders',
                                    tone: AppTone.accent,
                                    dot: false,
                                  ),
                                  AppStatusBadge(
                                    label: '$itemCount Items',
                                    tone: AppTone.info,
                                    dot: false,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (productQuantities.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      const Text(
                        'Products for this schedule',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ...productQuantities.entries.map((entry) {
                        final unit = productUnits[entry.key] ?? '';
                        final productName =
                            productNames[entry.key] ?? 'Unknown Product';
                        final productCategory =
                            productCategories[entry.key] ?? '';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      productName,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    if (productCategory.isNotEmpty)
                                      Text(
                                        productCategory,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textTertiary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Text(
                                _formatQuantity(entry.value, unit),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              );
            }),
          ],
        );

        return Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.sm,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: AppColors.surface,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              childrenPadding: EdgeInsets.zero,
              title: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: AppRadius.mdAll,
                    ),
                    child: const Icon(
                      Icons.agriculture_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          farmerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (farmerLocation.isNotEmpty)
                          Text(
                            farmerLocation,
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
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AppStatusBadge(
                      label: '${scheduleMap.length} Schedules',
                      tone: AppTone.primary,
                      dot: false,
                    ),
                    ...scheduleLabels.take(3).map((scheduleLabel) {
                      return AppStatusBadge(
                        label: scheduleLabel,
                        tone: AppTone.info,
                        icon: Icons.event_note_outlined,
                      );
                    }),
                  ],
                ),
              ),
              children: [
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Wide: summary and per-schedule details side by side.
                      if (deliverySummary != null &&
                          constraints.maxWidth >= 960) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: deliverySummary),
                            const SizedBox(width: AppSpacing.xl),
                            Expanded(child: scheduleDetails),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (deliverySummary != null) ...[
                            deliverySummary,
                            const SizedBox(height: AppSpacing.xl),
                          ],
                          scheduleDetails,
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return const AppSurface(
      child: AppEmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'No packaging data found',
        message: 'Try adjusting the date filter',
      ),
    );
  }
}
