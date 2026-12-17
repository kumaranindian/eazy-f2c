import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/farmer_group_header.dart';
import 'package:f2c/core/shared/logger/app_logger.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/models/bill_model.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:f2c/features/customer/services/bill_service.dart';
import 'package:f2c/features/customer/services/billing_calculator.dart';
import 'package:f2c/features/customer/services/pdf_service.dart';
import 'package:f2c/features/packaging/services/packing_service.dart';
import 'package:f2c/features/admin/presentation/widgets/order_details_dialog.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/admin/providers/farmer_providers.dart';
import 'package:f2c/features/admin/presentation/widgets/schedule_name_filter.dart';
import 'package:f2c/features/admin/utils/schedule_filter.dart';

// Provider for packaging orders (confirmed and preparing status)
final packagingOrdersProvider =
    StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('status', whereIn: ['confirmed', 'preparing'])
      .where('isDeleted', isEqualTo: false)
      .orderBy('createdAt', descending: false)
      .snapshots()
      .map((snapshot) {
        return snapshot.docs
            .map((doc) => OrderModel.fromFirestore(doc))
            .toList();
      });
});

// Provider for ready/packed orders (ready for delivery)
final inProgressPackagingProvider =
    StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('status', isEqualTo: 'ready')
      .where('isDeleted', isEqualTo: false)
      .orderBy('createdAt', descending: false)
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();
  });
});

class AdminPackagingPage extends ConsumerStatefulWidget {
  const AdminPackagingPage({super.key});

  @override
  ConsumerState<AdminPackagingPage> createState() => _AdminPackagingPageState();
}

class _AdminPackagingPageState extends ConsumerState<AdminPackagingPage> {
  bool _showOrderPicking = true;
  bool _showMobileFilters = false;
  String _searchQuery = '';
  String _selectedHub = 'All Hubs';
  String? _selectedSchedule;
  String _selectedStatus = 'All Statuses';
  String _selectedDateFilter = 'This Week';
  DateTime? _startDate;
  DateTime? _endDate;
  int _currentPage = 1;
  final int _itemsPerPage = 10;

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
          _startDate = now.subtract(Duration(days: now.weekday - 1));
          _endDate = now.add(Duration(days: 7 - now.weekday));
          break;
        case 'This Month':
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = DateTime(now.year, now.month + 1, 0);
          break;
        case 'This Quarter':
          final quarter = ((now.month - 1) ~/ 3) + 1;
          final startMonth = (quarter - 1) * 3 + 1;
          _startDate = DateTime(now.year, startMonth, 1);
          _endDate = DateTime(now.year, startMonth + 3, 0);
          break;
        case 'This Year':
          _startDate = DateTime(now.year, 1, 1);
          _endDate = DateTime(now.year, 12, 31);
          break;
        case 'Custom':
          // Will be set by date picker
          break;
        default:
          _startDate = null;
          _endDate = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final newOrdersAsync = ref.watch(packagingOrdersProvider);
    final inProgressAsync = ref.watch(inProgressPackagingProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isMobile = width < _mobileBreakpoint;
          final padding = width < 600 ? 16.0 : (width < 1200 ? 24.0 : 32.0);
          final gap = isMobile ? AppSpacing.lg : AppSpacing.xl;

          // The order list is paginated, so the whole tab scrolls as one
          // page at every width: header, stats, filters, then the list.
          return SingleChildScrollView(
            padding: EdgeInsets.all(padding),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: ResponsiveBreakpoints.contentMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPageHeader(),
                    SizedBox(height: gap),
                    _buildStatsCards(newOrdersAsync, inProgressAsync),
                    SizedBox(height: gap),
                    _buildTabBar(isMobile: isMobile),
                    const SizedBox(height: AppSpacing.lg),
                    _buildFiltersRow(isMobile: isMobile),
                    const SizedBox(height: AppSpacing.lg),
                    if (_showOrderPicking)
                      _buildOrderPickingTable(newOrdersAsync)
                    else
                      _buildFarmerPickingTab(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static const double _mobileBreakpoint = 700;

  Widget _buildPageHeader() {
    return AppPageHeader(
      title: 'Packaging',
      subtitle: 'Pick and pack confirmed orders before they go out for delivery.',
      breadcrumbs: const ['Dashboard', 'Packaging'],
      actions: [
        IconButton(
          icon: const Icon(Icons.calendar_today_outlined, size: 20),
          onPressed: () {},
          tooltip: DateFormat('dd MMM yyyy').format(DateTime.now()),
        ),
        IconButton(
          icon: const Icon(Icons.file_download_outlined, size: 20),
          onPressed: () {},
          tooltip: 'Export',
        ),
        IconButton(
          icon: const Icon(Icons.print_outlined, size: 20),
          onPressed: () {},
          tooltip: 'Print All',
        ),
      ],
    );
  }

  Widget _buildStatsCards(
    AsyncValue<List<OrderModel>> newOrders,
    AsyncValue<List<OrderModel>> inProgress,
  ) {
    final totalOrders =
        (newOrders.value?.length ?? 0) + (inProgress.value?.length ?? 0);
    final packedCount =
        inProgress.value?.where((o) => o.status == OrderStatus.ready).length ??
            0;
    final inProgressCount = inProgress.value
            ?.where((o) => o.status == OrderStatus.preparing)
            .length ??
        0;
    final pendingCount = newOrders.value
            ?.where((o) => o.status == OrderStatus.confirmed)
            .length ??
        0;
    final notifiedCount = 1; // Placeholder

    return AppStatGrid(
      minTileWidth: 180,
      children: [
        AppStatCard(
          label: 'Total Orders',
          value: totalOrders.toString(),
          icon: Icons.receipt_long_outlined,
          color: AppColors.info,
        ),
        AppStatCard(
          label: 'Packed',
          value: packedCount.toString(),
          icon: Icons.check_circle_outline,
          color: AppColors.success,
        ),
        AppStatCard(
          label: 'In Progress',
          value: inProgressCount.toString(),
          icon: Icons.inventory_2_outlined,
          color: AppColors.warning,
        ),
        AppStatCard(
          label: 'Pending',
          value: pendingCount.toString(),
          icon: Icons.pending_outlined,
          color: AppColors.accent,
        ),
        AppStatCard(
          label: 'Notified',
          value: notifiedCount.toString(),
          icon: Icons.notifications_outlined,
          color: AppColors.purple,
        ),
      ],
    );
  }

  Widget _buildTabBar({bool isMobile = false}) {
    final orderTab = _buildTab(
      'Order Picking',
      _showOrderPicking,
      Icons.inventory_2_outlined,
      isMobile: isMobile,
    );
    final farmerTab = _buildTab(
      'Farmer Picking Lists',
      !_showOrderPicking,
      Icons.agriculture_outlined,
      isMobile: isMobile,
    );

    // Segmented control: full width on phones, hugging its content above.
    final control = Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.neutralSoft,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
        children: isMobile
            ? [
                Expanded(child: orderTab),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: farmerTab),
              ]
            : [
                orderTab,
                const SizedBox(width: AppSpacing.xs),
                farmerTab,
              ],
      ),
    );

    if (isMobile) return control;
    return Align(alignment: Alignment.centerLeft, child: control);
  }

  Widget _buildTab(String label, bool isSelected, IconData icon,
      {bool isMobile = false,}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.mdAll,
        onTap: () {
          setState(() {
            _showOrderPicking = label == 'Order Picking';
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 40),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? AppSpacing.sm : AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.surface : Colors.transparent,
            borderRadius: AppRadius.mdAll,
            border: Border.all(
              color: isSelected ? AppColors.border : Colors.transparent,
            ),
            boxShadow: isSelected ? AppShadows.sm : null,
          ),
          child: Row(
            mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? AppColors.primary : AppColors.textTertiary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    fontSize: isMobile ? 13 : 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bordered box shared by the filter dropdowns, matching
  /// [ScheduleNameFilter].
  Widget _filterBox(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: AppRadius.smAll,
        color: AppColors.surfaceMuted,
      ),
      child: child,
    );
  }

  Widget _buildFiltersRow({bool isMobile = false}) {
    const dropdownStyle = TextStyle(fontSize: 13, color: AppColors.textPrimary);

    final searchField = AppSearchField(
      onChanged: (value) => setState(() => _searchQuery = value),
      hintText: 'Search by Order ID or Customer',
    );

    final filterControls = [
      _filterBox(
        Consumer(
          builder: (context, ref, child) {
            final hubsAsync = ref.watch(hubsStreamProvider);
            return hubsAsync.when(
              data: (hubs) {
                final hubNames = [
                  'All Hubs',
                  ...hubs.map((h) => h.name).toList(),
                ];
                final validValue =
                    hubNames.contains(_selectedHub) ? _selectedHub : 'All Hubs';
                return DropdownButton<String>(
                  value: validValue,
                  underline: const SizedBox(),
                  isDense: true,
                  style: dropdownStyle,
                  items: hubNames.map((hub) {
                    return DropdownMenuItem(
                      value: hub,
                      child: Text(hub, style: dropdownStyle),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedHub = value!),
                );
              },
              loading: () => DropdownButton<String>(
                value: 'All Hubs',
                underline: const SizedBox(),
                isDense: true,
                style: dropdownStyle,
                items: const [
                  DropdownMenuItem(
                    value: 'All Hubs',
                    child: Text('Loading...', style: dropdownStyle),
                  ),
                ],
                onChanged: null,
              ),
              error: (_, __) => DropdownButton<String>(
                value: 'All Hubs',
                underline: const SizedBox(),
                isDense: true,
                style: dropdownStyle,
                items: const [
                  DropdownMenuItem(
                    value: 'All Hubs',
                    child: Text('Error', style: dropdownStyle),
                  ),
                ],
                onChanged: null,
              ),
            );
          },
        ),
      ),
      Consumer(
        builder: (context, ref, child) {
          final scheduleOrders = <OrderModel>[
            ...(ref.watch(packagingOrdersProvider).valueOrNull ?? const <OrderModel>[]),
            ...(ref.watch(inProgressPackagingProvider).valueOrNull ?? const <OrderModel>[]),
          ];
          return ScheduleNameFilter(
            orders: scheduleOrders,
            selected: _selectedSchedule,
            onChanged: (value) => setState(() {
              _currentPage = 1;
              _selectedSchedule = value;
            }),
          );
        },
      ),
      _filterBox(
        DropdownButton<String>(
          value: _selectedStatus,
          underline: const SizedBox(),
          isDense: true,
          style: dropdownStyle,
          items:
              ['All Statuses', 'Packed', 'Pending', 'Notified'].map((status) {
            return DropdownMenuItem(
              value: status,
              child: Text(status, style: dropdownStyle),
            );
          }).toList(),
          onChanged: (value) => setState(() => _selectedStatus = value!),
        ),
      ),
      _filterBox(
        DropdownButton<String>(
          value: _selectedDateFilter,
          underline: const SizedBox(),
          isDense: true,
          style: dropdownStyle,
          items: [
            'This Week',
            'This Month',
            'This Quarter',
            'This Year',
            'Custom',
          ].map((filter) {
            return DropdownMenuItem(
              value: filter,
              child: Text(filter, style: dropdownStyle),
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
      if (_selectedDateFilter == 'Custom' &&
          _startDate != null &&
          _endDate != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.35),
            ),
            borderRadius: AppRadius.smAll,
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
              Text(
                '${DateFormat('dd MMM').format(_startDate!)} - ${DateFormat('dd MMM yyyy').format(_endDate!)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: AppRadius.smAll,
                onTap: () => _showDateRangePicker(),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];

    final filterButton = OutlinedButton.icon(
      onPressed: () {},
      icon: const Icon(Icons.filter_list, size: 18),
      label: const Text('Filter'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                tooltip: _showMobileFilters ? 'Hide filters' : 'Filters',
                isSelected: _showMobileFilters,
                icon: const Icon(Icons.tune, size: 20),
                selectedIcon: const Icon(Icons.close, size: 20),
                style: IconButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  side: const BorderSide(color: AppColors.borderStrong),
                ),
                onPressed: () => setState(
                  () => _showMobileFilters = !_showMobileFilters,
                ),
              ),
            ],
          ),
          if (_showMobileFilters) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: filterControls,
            ),
          ],
        ],
      );
    }

    return AppToolbar(
      search: searchField,
      searchMaxWidth: 380,
      filters: filterControls,
      trailing: [filterButton],
    );
  }

  Widget _buildOrderPickingTable(AsyncValue<List<OrderModel>> ordersAsync) {
    return ordersAsync.when(
      data: (orders) {
        final filteredOrders = _filterOrders(orders);

        if (filteredOrders.isEmpty) {
          return _buildEmptyState();
        }

        final totalPages = (filteredOrders.length / _itemsPerPage).ceil();
        final startIndex = (_currentPage - 1) * _itemsPerPage;
        final endIndex =
            (startIndex + _itemsPerPage).clamp(0, filteredOrders.length);
        final paginatedOrders = filteredOrders.sublist(startIndex, endIndex);

        // A real table on wide panes, one card per order on narrow ones.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDataTable<OrderModel>(
              items: paginatedOrders,
              shrinkWrap: true,
              minTableWidth: 900,
              cardBreakpoint: 840,
              rowHeight: 60,
              mobileCardBuilder: (context, order) => _buildOrderCard(order),
              columns: [
                AppTableColumn(
                  label: 'Pkg / Order ID',
                  flex: 2,
                  cellBuilder: (context, order) => _buildIdsCell(order),
                ),
                AppTableColumn(
                  label: 'Customer',
                  flex: 2,
                  cellBuilder: (context, order) => _buildTextCell(
                    order.customerName,
                    strong: true,
                  ),
                ),
                AppTableColumn(
                  label: 'Schedule',
                  flex: 2,
                  cellBuilder: (context, order) => _buildTextCell(
                    order.scheduleName ?? order.scheduleId ?? 'N/A',
                  ),
                ),
                AppTableColumn(
                  label: 'Hub',
                  cellBuilder: (context, order) =>
                      _buildTextCell(order.hubName ?? 'N/A'),
                ),
                AppTableColumn(
                  label: 'Delivery',
                  flex: 2,
                  cellBuilder: (context, order) =>
                      _buildTextCell(_deliveryInfo(order)),
                ),
                AppTableColumn(
                  label: 'Items',
                  width: 64,
                  cellBuilder: (context, order) =>
                      _buildTextCell('${order.items.length}'),
                ),
                AppTableColumn(
                  label: 'Status',
                  width: 110,
                  cellBuilder: (context, order) =>
                      _buildStatusBadge(_getOrderStatus(order)),
                ),
                AppTableColumn(
                  label: 'Actions',
                  width: 224,
                  isActions: true,
                  cellBuilder: (context, order) => _buildActionsCell(order),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _buildPaginationControls(filteredOrders.length, totalPages),
          ],
        );
      },
      loading: () => const AppSurface(
        child: AppLoadingState(message: 'Loading packing orders…'),
      ),
      error: (error, stack) => const AppSurface(
        child: AppErrorState(
          title: 'Unable to load packing orders. Please try again.',
        ),
      ),
    );
  }

  String _deliveryInfo(OrderModel order) {
    return order.deliveryDate != null
        ? '${DateFormat('dd MMM').format(order.deliveryDate!)}${order.deliveryTimeSlot != null ? ', ${order.deliveryTimeSlot}' : ''}'
        : 'N/A';
  }

  Widget _buildIdsCell(OrderModel order) {
    // Use stored packagingId if available, otherwise generate on-the-fly
    final pkgId =
        order.packagingId ?? 'PKG${order.id.substring(0, 8).toUpperCase()}';
    final orderId = 'ORD${order.id.substring(0, 8).toUpperCase()}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          pkgId,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.purple,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          orderId,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.info,
          ),
        ),
      ],
    );
  }

  Widget _buildTextCell(String text, {bool strong = false}) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
        color: strong ? AppColors.textPrimary : AppColors.textSecondary,
      ),
    );
  }

  AppTone _statusTone(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return AppTone.info;
      case 'preparing':
        return AppTone.warning;
      case 'packed':
        return AppTone.success;
      case 'notified':
        return AppTone.purple;
      default:
        return AppTone.neutral;
    }
  }

  Widget _buildStatusBadge(String status) {
    return AppStatusBadge(label: status, tone: _statusTone(status));
  }

  /// Mobile replacement for a table row: the same data and the same actions
  /// as the desktop row, stacked into a tappable-friendly card.
  Widget _buildOrderCard(OrderModel order) {
    final pkgId =
        order.packagingId ?? 'PKG${order.id.substring(0, 8).toUpperCase()}';
    final orderId = 'ORD${order.id.substring(0, 8).toUpperCase()}';
    final status = _getOrderStatus(order);
    final scheduleInfo = order.scheduleName ?? order.scheduleId ?? 'N/A';
    final hubInfo = order.hubName ?? 'N/A';
    final deliveryInfo = _deliveryInfo(order);

    Widget detail(IconData icon, String label, String value) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: AppColors.textMuted),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 72,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final primaryLabel = status == 'Pending'
        ? 'Start'
        : status == 'Preparing'
            ? 'Continue'
            : status == 'Packed'
                ? 'Notify'
                : null;

    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildStatusBadge(status),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.md,
            children: [
              Text(
                pkgId,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.purple,
                ),
              ),
              Text(
                orderId,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.xs),
          detail(Icons.event_note_outlined, 'Schedule', scheduleInfo),
          detail(Icons.store_outlined, 'Hub', hubInfo),
          detail(Icons.local_shipping_outlined, 'Delivery', deliveryInfo),
          detail(
            Icons.shopping_basket_outlined,
            'Items',
            '${order.items.length}',
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              if (primaryLabel != null)
                Expanded(
                  child: ElevatedButton(
                    onPressed: status == 'Packed'
                        ? () {}
                        : () => _showPackingDialog(order),
                    child: Text(primaryLabel),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                icon: const Icon(Icons.visibility_outlined, size: 20),
                onPressed: () => _showOrderDetails(order),
                tooltip: 'View',
              ),
              IconButton.outlined(
                icon: const Icon(Icons.send_outlined, size: 20),
                onPressed: () {},
                tooltip: 'Send',
              ),
              IconButton.outlined(
                icon: const Icon(Icons.print_outlined, size: 20),
                onPressed: () => _printPackingSlip(order),
                tooltip: 'Print',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionsCell(OrderModel order) {
    final status = _getOrderStatus(order);
    final compactButton = ElevatedButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );
    const iconConstraints = BoxConstraints(minWidth: 36, minHeight: 36);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (status == 'Pending')
          ElevatedButton(
            onPressed: () => _showPackingDialog(order),
            style: compactButton,
            child: const Text('Start'),
          )
        else if (status == 'Preparing')
          ElevatedButton(
            onPressed: () => _showPackingDialog(order),
            style: compactButton,
            child: const Text('Continue'),
          )
        else if (status == 'Packed')
          ElevatedButton(
            onPressed: () {},
            style: compactButton,
            child: const Text('Notify'),
          ),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          icon: const Icon(Icons.visibility_outlined, size: 20),
          onPressed: () => _showOrderDetails(order),
          tooltip: 'View',
          constraints: iconConstraints,
        ),
        IconButton(
          icon: const Icon(Icons.send_outlined, size: 20),
          onPressed: () {},
          tooltip: 'Send',
          constraints: iconConstraints,
        ),
        IconButton(
          icon: const Icon(Icons.print_outlined, size: 20),
          onPressed: () => _printPackingSlip(order),
          tooltip: 'Print',
          constraints: iconConstraints,
        ),
      ],
    );
  }

  String _getOrderStatus(OrderModel order) {
    if (order.status == OrderStatus.confirmed) {
      return 'Pending';
    } else if (order.status == OrderStatus.preparing) {
      return 'Preparing';
    } else if (order.status == OrderStatus.ready) {
      return 'Packed';
    }
    return 'Pending';
  }

  Widget _buildPaginationControls(int totalItems, int totalPages) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      // Wrap instead of Row: identical when there's room for both pieces on
      // one line, but drops to a second line on very narrow screens instead
      // of overflowing.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            'Showing ${(_currentPage - 1) * _itemsPerPage + 1}-${(_currentPage * _itemsPerPage).clamp(0, totalItems)} of $totalItems',
            style: const TextStyle(fontSize: 13, color: AppColors.textTertiary),
          ),
          if (totalPages > 1)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                  tooltip: 'Previous page',
                  icon: const Icon(Icons.chevron_left, size: 20),
                  onPressed: _currentPage > 1
                      ? () => setState(() => _currentPage--)
                      : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(
                    'Page $_currentPage of $totalPages',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Next page',
                  icon: const Icon(Icons.chevron_right, size: 20),
                  onPressed: _currentPage < totalPages
                      ? () => setState(() => _currentPage++)
                      : null,
                ),
              ],
            ),
        ],
      ),
    );
  }

  List<OrderModel> _filterOrders(List<OrderModel> orders) {
    var filtered = orders;

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((order) {
        return order.customerName.toLowerCase().contains(query) ||
            order.id.toLowerCase().contains(query);
      }).toList();
    }

    // Apply hub filter
    if (_selectedHub != 'All Hubs') {
      filtered = filtered.where((order) {
        return order.hubName == _selectedHub;
      }).toList();
    }

    // Apply schedule name filter
    filtered = ScheduleFilter.apply(filtered, _selectedSchedule);

    // Apply status filter
    if (_selectedStatus != 'All Statuses') {
      filtered = filtered.where((order) {
        final status = _getOrderStatus(order);
        return status == _selectedStatus;
      }).toList();
    }

    // Apply date filter
    if (_startDate != null && _endDate != null) {
      filtered = filtered.where((order) {
        final orderDate = order.deliveryDate ?? order.createdAt;
        final dateOnly = DateTime(
          orderDate.year,
          orderDate.month,
          orderDate.day,
        );
        final start =
            DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
        final end = DateTime(
            _endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);
        return dateOnly.isAfter(start.subtract(const Duration(days: 1))) &&
            dateOnly.isBefore(end.add(const Duration(days: 1)));
      }).toList();
    }

    return filtered;
  }

  Widget _buildEmptyState() {
    return const AppSurface(
      child: AppEmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'No orders to pack',
      ),
    );
  }

  Widget _buildFarmerPickingTab() {
    return const AppSurface(
      child: AppEmptyState(
        icon: Icons.agriculture_outlined,
        title: 'Farmer Picking Lists - Coming Soon',
      ),
    );
  }

  Future<void> _showPackingDialog(OrderModel order) async {
    // Just show the dialog - status will be updated when user saves
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => PackingDialog(order: order),
      );
    }
  }

  void _showOrderDetails(OrderModel order) {
    showDialog(
      context: context,
      builder: (context) => OrderDetailsDialog(order: order),
    );
  }

  /// Opens the order's bill in a new tab for browser print / save as PDF.
  Future<void> _printPackingSlip(OrderModel order) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bill = await BillService().getOrCreateBillForOrder(
        order: order,
        createdBy: ref.read(currentUserProvider).valueOrNull?.id ?? 'admin',
      );
      if (bill == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No bill found for this order yet.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      await PdfService().downloadBillPdf(bill);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
              'Bill opened in new tab. Use browser print (Ctrl+P) to print or save as PDF.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      AppLogger.error('Failed to open bill for printing', e);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Unable to open the bill. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showDateRangePicker() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _selectedDateFilter = 'Custom';
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }
}

// Packing Dialog (simplified - reuse from old file)
class PackingDialog extends ConsumerStatefulWidget {
  final OrderModel order;

  /// Override for tests; defaults to the Firestore-backed service.
  final PackingService? packingService;

  const PackingDialog({super.key, required this.order, this.packingService});

  @override
  ConsumerState<PackingDialog> createState() => _PackingDialogState();
}

class _PackingDialogState extends ConsumerState<PackingDialog> {
  /// Quantity entered for THIS packing session only, per productId.
  final Map<String, double> _packNow = {};
  final Map<String, TextEditingController> _controllers = {};

  /// Items the packer chose to close at their packed quantity this session
  /// (e.g. 7.92 of 8 kg): the balance is neither pending nor billed.
  final Set<String> _closeNow = {};
  late final PackingService _packingService =
      widget.packingService ?? PackingService();
  bool _isProcessing = false;
  Map<String, String> _farmerNamesById = {};

  // One id per logical submission; kept across retries of the same payload so
  // a timed-out request that did commit is recognised and not re-applied.
  String _operationId = _newOperationId();
  String? _lastAttemptSignature;

  static String _newOperationId() {
    final random = math.Random.secure();
    final suffix = List.generate(
      12,
      (_) => random.nextInt(36).toRadixString(36),
    ).join();
    return 'op_${DateTime.now().microsecondsSinceEpoch}_$suffix';
  }

  double _remainingOf(OrderItem item) =>
      PackingCalculator.remainingQuantityOf(widget.order, item);

  double _packedOf(OrderItem item) =>
      PackingCalculator.packedQuantityOf(widget.order, item);

  @override
  void initState() {
    super.initState();
    // Nothing is pre-filled: an item is only packed when the packer enters a
    // quantity (or taps "Pack remaining") for it. Pre-filling the remaining
    // quantity made untouched items get packed along with the edited one.
    for (final item in widget.order.items) {
      _packNow[item.productId] = 0;
      _controllers[item.productId] = TextEditingController();
    }
  }

  void _setPackNow(OrderItem item, double value) {
    final next = value.isNaN || value < 0 ? 0.0 : value;
    setState(() {
      _packNow[item.productId] = next;
      _controllers[item.productId]?.text =
          next == 0 ? '' : _formatQuantity(next);
    });
  }

  /// Quantity that will be packed in total for [item] if this session saves.
  double _packedAfterSession(OrderItem item) => BillingCalculator.fromMilli(
        BillingCalculator.toMilli(_packedOf(item)) +
            BillingCalculator.toMilli(_packNow[item.productId] ?? 0),
      );

  void _toggleClose(OrderItem item) {
    setState(() {
      if (!_closeNow.remove(item.productId)) _closeNow.add(item.productId);
    });
  }

  void _packAllRemaining() {
    for (final item in widget.order.items) {
      final remaining = _remainingOf(item);
      if (remaining > 0) _setPackNow(item, remaining);
    }
  }

  static String _formatQuantity(double value) {
    final text = value.toStringAsFixed(3);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  int get _itemsPackingNow => widget.order.items
      .where((i) => BillingCalculator.toMilli(_packNow[i.productId] ?? 0) > 0)
      .length;

  /// Null when valid, otherwise a message for the item's field.
  String? _validationError(OrderItem item) {
    final value = _packNow[item.productId] ?? 0;
    if (value.isNaN || value < 0) return 'Must be 0 or more';
    if (_closeNow.contains(item.productId) && _packedAfterSession(item) <= 0) {
      return 'Enter packed qty to adjust';
    }
    return null;
  }

  bool get _hasInvalidEntry =>
      widget.order.items.any((item) => _validationError(item) != null);

  bool get _hasEntries =>
      widget.order.items.any((i) => (_packNow[i.productId] ?? 0) > 0);

  /// True when, after this session, nothing remains to pack.
  bool get _completesOrder => widget.order.items.every((item) {
        if (_closeNow.contains(item.productId)) return true;
        final after = BillingCalculator.toMilli(_remainingOf(item)) -
            BillingCalculator.toMilli(_packNow[item.productId] ?? 0);
        return after <= 0;
      });

  String? _resolveFarmerName(OrderItem item) {
    if (item.farmerName != null && item.farmerName!.isNotEmpty) {
      return item.farmerName;
    }
    if (item.farmerId != null) {
      return _farmerNamesById[item.farmerId];
    }
    return null;
  }

  @override
  void dispose() {
    for (var controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(farmersStreamProvider).whenData((farmers) {
      _farmerNamesById = {
        for (final farmer in farmers) farmer.id: farmer.effectiveName,
      };
    });
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;
    // Wide screens: checklist on the left, billing summary on the right.
    final twoPane = screenSize.width >= 1100;
    final pad = isMobile ? 16.0 : 24.0;
    final theme = Theme.of(context);

    final submitDisabled = _isProcessing ||
        _hasInvalidEntry ||
        (!_hasEntries &&
            _closeNow.isEmpty &&
            !PackingCalculator.isFullyPacked(widget.order));
    final submitButton = ElevatedButton.icon(
      onPressed: submitDisabled ? null : _submit,
      icon: _isProcessing
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined, size: 18),
      label: Text(
        _completesOrder ? 'Save & Mark Packed' : 'Save Partial Packing',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20),
      ),
    );
    final cancelButton = OutlinedButton(
      onPressed: () => Navigator.pop(context),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
      child: const Text('Cancel'),
    );

    // "Pack items" heading with the session counter and bulk actions.
    final checklistHeader = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pack items',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Packing now: $_itemsPackingNow of ${widget.order.items.length} items',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        const Tooltip(
          message:
              'Enter the quantity packed in this session only for the items you are packing now; items left empty are not changed. Earlier sessions are kept; the order is billed and sent to delivery only once everything is packed.',
          triggerMode: TooltipTriggerMode.tap,
          showDuration: Duration(seconds: 10),
          constraints: BoxConstraints(maxWidth: 320),
          padding: EdgeInsets.all(12),
          child: Padding(
            padding: EdgeInsets.all(8),
            child: Icon(
              Icons.info_outline,
              size: 20,
              color: AppColors.textTertiary,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.sync, size: 20, color: AppColors.info),
          tooltip: 'Sync Order & Bill',
          onPressed: _isProcessing ? null : _syncOrderAndBill,
        ),
        const SizedBox(width: AppSpacing.xs),
        TextButton.icon(
          onPressed: _isProcessing ? null : _packAllRemaining,
          icon: const Icon(Icons.done_all, size: 18),
          label: Text(
            isMobile ? 'Pack all' : 'Pack all remaining',
          ),
        ),
      ],
    );

    final itemRows = buildFarmerGroupedWidgets(
      widget.order.items,
      farmerIdOf: (item) => item.farmerId,
      farmerNameOf: _resolveFarmerName,
      itemBuilder: (item, _) => _buildPackItemRow(item, isMobile),
    );

    final summary = <Widget>[
      _buildBillingSummary(),
      if (!_completesOrder &&
          (_hasEntries || widget.order.items.any((i) => _packedOf(i) > 0)))
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed:
                  _isProcessing || _hasInvalidEntry ? null : _confirmShortClose,
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Close short & finalize'),
            ),
          ),
        ),
    ];

    final Widget body;
    if (twoPane) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(
              primary: false,
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(pad, 20, AppSpacing.md, pad),
              children: [
                checklistHeader,
                const SizedBox(height: AppSpacing.md),
                ...itemRows,
              ],
            ),
          ),
          SizedBox(
            width: 340,
            child: ListView(
              primary: false,
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(AppSpacing.md, 20, pad, pad),
              children: summary,
            ),
          ),
        ],
      );
    } else {
      // Single column: everything between the header and the pinned action
      // bar scrolls, so the buttons are always reachable.
      body = ListView(
        padding: EdgeInsets.all(pad),
        shrinkWrap: true,
        children: [
          checklistHeader,
          const SizedBox(height: AppSpacing.md),
          ...itemRows,
          const SizedBox(height: 4),
          ...summary,
        ],
      );
    }

    // AppDialog: centred dialog on larger screens, full-screen with the
    // actions pinned at the bottom on phones.
    return AppDialog(
      title: 'Pack Order #${widget.order.id.substring(0, 8)}',
      subtitle:
          '${widget.order.customerName}  ·  ${DateFormat('dd/MM/yyyy').format(widget.order.createdAt)}',
      icon: Icons.inventory_2_outlined,
      iconTone: AppTone.purple,
      maxWidth: twoPane ? 1080 : 640,
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      onClose: () => Navigator.pop(context),
      actions: isMobile
          ? [
              Row(
                children: [
                  Expanded(child: cancelButton),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(flex: 2, child: submitButton),
                ],
              ),
            ]
          : [cancelButton, submitButton],
      child: body,
    );
  }

  Widget _buildFarmerNameTag(String? farmerName) {
    if (farmerName == null || farmerName.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.agriculture_outlined,
            size: 13,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              farmerName,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textTertiary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackItemRow(OrderItem item, bool isMobile) {
    final orderedQty = item.quantity;
    final packedSoFar = _packedOf(item);
    final remaining = _remainingOf(item);
    final packNow = _packNow[item.productId] ?? 0;
    final error = _validationError(item);
    final farmerName = _resolveFarmerName(item);
    final done = remaining == 0;

    String amount(double qty) => '₹${BillingCalculator.lineAmount(
          unitPrice: item.price,
          quantity: qty,
        ).toStringAsFixed(2)}';

    void setPackNow(double value) => _setPackNow(item, value);

    void decrement() => setPackNow(packNow - _getIncrementStep(item.unit));
    void increment() => setPackNow(packNow + _getIncrementStep(item.unit));

    void onQuantityTextChanged(String value) {
      final parsed = double.tryParse(value);
      setState(() => _packNow[item.productId] = parsed ?? 0);
    }

    // A larger minimum tap target than the icons' visual size, so +/- are
    // comfortable to tap on a touch screen without changing their look.
    const stepButtonConstraints = BoxConstraints(minWidth: 40, minHeight: 40);

    final quantityField = TextField(
      controller: _controllers[item.productId],
      enabled: !done && !_isProcessing,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        border: OutlineInputBorder(borderRadius: AppRadius.mdAll),
        hintText: '0',
        errorText: error,
        errorMaxLines: 2,
        errorStyle: const TextStyle(fontSize: 10),
      ),
      onChanged: onQuantityTextChanged,
    );

    final stepper = Row(
      mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
      children: [
        IconButton.outlined(
          icon: const Icon(Icons.remove, size: 20),
          onPressed: done || _isProcessing ? null : decrement,
          padding: EdgeInsets.zero,
          constraints: stepButtonConstraints,
        ),
        const SizedBox(width: 8),
        if (isMobile)
          Expanded(child: quantityField)
        else
          SizedBox(width: 72, child: quantityField),
        const SizedBox(width: 8),
        IconButton.outlined(
          icon: const Icon(Icons.add, size: 20),
          onPressed: done || _isProcessing ? null : increment,
          padding: EdgeInsets.zero,
          constraints: stepButtonConstraints,
        ),
      ],
    );

    const metricLabelStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: AppColors.textTertiary,
    );

    Widget column(String label, Color color, String value, String sub) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: metricLabelStyle),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            Text(
              sub,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      );
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.productName,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: isMobile ? 15 : 14.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (done)
              const AppStatusBadge(
                label: 'Packed',
                tone: AppTone.success,
                icon: Icons.check,
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '₹${item.price.toStringAsFixed(0)}/${item.unit}',
          style: const TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
        ),
        _buildFarmerNameTag(farmerName),
      ],
    );

    final packedAfter = _packedAfterSession(item);
    final closing = _closeNow.contains(item.productId);
    final unbilled = BillingCalculator.fromMilli(
      math.max(
        0,
        BillingCalculator.toMilli(orderedQty) -
            BillingCalculator.toMilli(packedAfter),
      ),
    );
    final canAdjust = !done && packedAfter > 0 && unbilled > 0;

    const noteStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: AppColors.warning,
    );

    final packRemainingButton = done
        ? (item.packingClosed && unbilled > 0
            ? Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Closed at ${_formatQuantity(packedSoFar)} ${item.unit}; '
                  '${_formatQuantity(unbilled)} ${item.unit} not billed',
                  style: noteStyle,
                ),
              )
            : const SizedBox.shrink())
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    onPressed:
                        _isProcessing ? null : () => setPackNow(remaining),
                    child: Text(
                      'Pack remaining (${_formatQuantity(remaining)} ${item.unit})',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  IconButton(
                    tooltip: closing
                        ? 'Undo: keep remaining quantity pending'
                        : 'Adjust to packed quantity (balance not billed)',
                    icon: Icon(
                      Icons.sync,
                      size: 20,
                      color: closing ? AppColors.warning : null,
                    ),
                    onPressed: _isProcessing || (!canAdjust && !closing)
                        ? null
                        : () => _toggleClose(item),
                  ),
                ],
              ),
              if (closing)
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Text(
                    'Will close at ${_formatQuantity(packedAfter)} ${item.unit}; '
                    '${_formatQuantity(unbilled)} ${item.unit} '
                    '(${amount(unbilled)}) will not be billed',
                    style: noteStyle,
                  ),
                ),
            ],
          );

    final metricsBackground = BoxDecoration(
      color: done ? AppColors.surface : AppColors.surfaceMuted,
      borderRadius: AppRadius.mdAll,
    );

    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 12 : 14),
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: done ? AppColors.primarySubtle : AppColors.surface,
        border: Border.all(
          color: done
              ? AppColors.success.withValues(alpha: 0.35)
              : AppColors.border,
        ),
        borderRadius: AppRadius.lgAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 12),
          if (isMobile) ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              decoration: metricsBackground,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  column(
                    'ORDERED',
                    AppColors.info,
                    '${_formatQuantity(orderedQty)} ${item.unit}',
                    amount(orderedQty),
                  ),
                  column(
                    'PACKED',
                    AppColors.success,
                    '${_formatQuantity(packedSoFar)} ${item.unit}',
                    amount(packedSoFar),
                  ),
                  column(
                    'REMAINING',
                    remaining == 0 ? AppColors.textMuted : AppColors.error,
                    '${_formatQuantity(remaining)} ${item.unit}',
                    amount(remaining),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  'PACK NOW',
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 0.5,
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  amount(packNow),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            stepper,
            packRemainingButton,
          ] else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: metricsBackground,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  column(
                    'ORDERED',
                    AppColors.info,
                    '${orderedQty.toStringAsFixed(2)} ${item.unit}',
                    amount(orderedQty),
                  ),
                  column(
                    'PACKED SO FAR',
                    AppColors.success,
                    '${packedSoFar.toStringAsFixed(2)} ${item.unit}',
                    amount(packedSoFar),
                  ),
                  column(
                    'REMAINING',
                    remaining == 0 ? AppColors.textMuted : AppColors.error,
                    '${remaining.toStringAsFixed(2)} ${item.unit}',
                    amount(remaining),
                  ),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PACK NOW',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.5,
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        stepper,
                        const SizedBox(height: 4),
                        Text(
                          amount(packNow),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textTertiary,
                          ),
                        ),
                        packRemainingButton,
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBillingSummary() {
    // Derived from persisted packed quantities plus this session's entries;
    // never from a running total. Price is the order-level snapshot.
    final items = widget.order.items;
    final orderedTotal = BillingCalculator.subtotal(items, (i) => i.quantity);
    final packedValue = BillingCalculator.subtotal(items, (i) => _packedOf(i));
    final sessionValue = BillingCalculator.subtotal(
      items,
      (i) => _packNow[i.productId] ?? 0,
    );
    final afterSession = packedValue + sessionValue;
    final difference = afterSession - orderedTotal;

    Widget line(String label, String value, {Color? color, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                  color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              value,
              style: TextStyle(
                fontSize: bold ? 15 : 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                color: color ?? AppColors.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppFormSectionLabel('Billing summary'),
          line('Ordered value', '₹${orderedTotal.toStringAsFixed(2)}'),
          line(
            'Packed in earlier sessions',
            '₹${packedValue.toStringAsFixed(2)}',
          ),
          line('This session', '₹${sessionValue.toStringAsFixed(2)}'),
          const Divider(height: 16),
          line(
            'Packed value after save',
            '₹${afterSession.toStringAsFixed(2)}',
            bold: true,
          ),
          line(
            'Vs ordered',
            '${difference > 0 ? '+' : ''}₹${difference.toStringAsFixed(2)}',
            color: difference == 0
                ? AppColors.textTertiary
                : (difference > 0 ? AppColors.success : AppColors.error),
          ),
        ],
      ),
    );
  }

  double _getIncrementStep(String unit) {
    final lowerUnit = unit.toLowerCase();
    if (lowerUnit.contains('g') || lowerUnit.contains('gram')) {
      return 1.0;
    }
    if (lowerUnit.contains('kg') || lowerUnit.contains('kilogram')) {
      return 0.25;
    }
    if (lowerUnit.contains('l') || lowerUnit.contains('liter')) {
      return 0.25;
    }
    if (lowerUnit.contains('piece') ||
        lowerUnit.contains('pc') ||
        lowerUnit.contains('nos')) {
      return 1.0;
    }
    return 0.25; // Default increment
  }

  Future<void> _syncOrderAndBill() async {
    setState(() => _isProcessing = true);

    try {
      final billService = BillService();

      // Get bill for this order
      final bill = await billService.getBillByOrderId(widget.order.id);

      if (bill == null) {
        // No bill exists - show message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  '⚠️ No bill found for this order. Bill will be created when order is packed.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Compare order items with bill items
      final mismatches = <String>[];
      bool hasDiscrepancy = false;

      // Check each order item
      for (var orderItem in widget.order.items) {
        final billItem = bill.items.cast<BillItemModel?>().firstWhere(
              (bi) => bi?.productId == orderItem.productId,
              orElse: () => null,
            );

        if (billItem == null) {
          mismatches.add('${orderItem.productName}: Missing in bill');
          hasDiscrepancy = true;
        } else {
          // Check if quantities match
          final billQty = billItem.actualQuantity ?? billItem.orderedQuantity;
          if ((billQty - orderItem.quantity).abs() > 0.01) {
            mismatches.add(
                '${orderItem.productName}: Bill shows $billQty ${orderItem.unit}, Order has ${orderItem.quantity} ${orderItem.unit}');
            hasDiscrepancy = true;
          }
        }
      }

      // Check for extra items in bill
      for (var billItem in bill.items) {
        final orderItem = widget.order.items.cast<OrderItem?>().firstWhere(
              (oi) => oi?.productId == billItem.productId,
              orElse: () => null,
            );

        if (orderItem == null) {
          mismatches.add('${billItem.productName}: In bill but not in order');
          hasDiscrepancy = true;
        }
      }

      if (!hasDiscrepancy) {
        // Everything is in sync
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 12),
                  Text('✓ Order and bill are in sync'),
                ],
              ),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        // Show mismatches and offer to fix
        if (mounted) {
          final shouldFix = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.warning, color: Colors.orange),
                  SizedBox(width: 12),
                  Text('Sync Issues Found'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Found ${mismatches.length} mismatch(es) between order and bill:',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    ...mismatches.map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('• ',
                                  style: TextStyle(color: Colors.orange)),
                              Expanded(child: Text(m)),
                            ],
                          ),
                        )),
                    const SizedBox(height: 16),
                    const Text(
                      'Would you like to update the bill to match the current order?',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.warning,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Fix & Sync'),
                ),
              ],
            ),
          );

          if (shouldFix == true) {
            // Only a draft bill is re-derived; final bills are immutable.
            await billService.syncDraftBillWithOrder(
              orderId: widget.order.id,
              updatedBy: 'admin',
            );
          }
        }
      }
    } catch (e) {
      AppLogger.error('Bill sync check failed', e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Unable to verify the bill for this order. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  /// Saves this session (if anything was entered) and, when nothing remains
  /// (or the packer explicitly closes the order short), finalizes the order
  /// and bill. Both steps are idempotent, so a retry is always safe.
  Future<void> _submit({String? shortCloseReason}) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final lines = [
      for (final item in widget.order.items)
        if ((_packNow[item.productId] ?? 0) > 0)
          PackingLine(
            productId: item.productId,
            quantity: _packNow[item.productId]!,
          ),
    ];
    final signature = lines
        .map((l) => '${l.productId}:${BillingCalculator.toMilli(l.quantity)}')
        .followedBy((_closeNow.toList()..sort()).map((id) => 'close:$id'))
        .join('|');
    if (signature != _lastAttemptSignature) {
      _operationId = _newOperationId();
      _lastAttemptSignature = signature;
    }

    try {
      final packedBy = ref.read(currentUserProvider).valueOrNull?.id ?? 'admin';
      var fullyPacked = PackingCalculator.isFullyPacked(widget.order);
      if (lines.isNotEmpty || _closeNow.isNotEmpty) {
        final result = await _packingService.savePackingSession(
          orderId: widget.order.id,
          operationId: _operationId,
          lines: lines,
          packedBy: packedBy,
          closeProductIds: {..._closeNow},
        );
        fullyPacked = result.packingStatus == 'fully_packed';
      }

      var finalized = false;
      if (fullyPacked || shortCloseReason != null) {
        await _packingService.finalizeOrder(
          orderId: widget.order.id,
          finalizedBy: packedBy,
          shortCloseReason: fullyPacked ? null : shortCloseReason,
        );
        finalized = true;
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(finalized
                      ? 'Order packed and bill finalized'
                      : 'Partial packing saved. Order stays in packaging.'),
                ),
              ],
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on PackingException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      AppLogger.error('Failed to save packing', e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Unable to save packing. Tap save again to retry safely.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _confirmShortClose() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Close order short?'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Reason (required)',
            helperText: 'Unpacked quantities will not be billed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Close & finalize'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason != null && reason.isNotEmpty) {
      await _submit(shortCloseReason: reason);
    }
  }
}

// Packing Slip Dialog (simplified)
class PackingSlipDialog extends StatelessWidget {
  final OrderModel order;

  const PackingSlipDialog({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Packing Slip #${order.id.substring(0, 8)}',
      icon: Icons.receipt_long_outlined,
      iconTone: AppTone.info,
      maxWidth: 600,
      onClose: () => Navigator.pop(context),
      actions: [
        ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Print'),
        ),
      ],
      child: const Text('Packing slip details here...'),
    );
  }
}
