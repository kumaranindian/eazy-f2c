import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/shared/logger/app_logger.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/presentation/widgets/edit_order_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/order_details_dialog.dart';
import 'package:f2c/features/admin/presentation/widgets/schedule_name_filter.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/admin/utils/schedule_filter.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:f2c/features/customer/models/bill_model.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/services/bill_service.dart';
import 'package:f2c/features/packaging/services/order_recovery_service.dart';
import 'package:f2c/features/packaging/services/packing_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

// Provider for all orders
final adminOrdersProvider = StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('isDeleted', isEqualTo: false)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();
  });
});

class AdminOrdersPage extends ConsumerStatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  String _selectedStatus = 'all';
  String _searchQuery = '';
  String _selectedHub = 'All HUBs';
  String? _selectedSchedule;
  String _selectedDateFilter = 'This Week';
  DateTime? _startDate;
  DateTime? _endDate;
  int _currentPage = 1;
  final int _itemsPerPage = 10;
  bool _isReverting = false;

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
    final ordersAsync = ref.watch(adminOrdersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AppPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            SizedBox(height: context.sectionGap),
            _buildStatsCards(ordersAsync),
            SizedBox(height: context.sectionGap),
            _buildFiltersRow(),
            const SizedBox(height: AppSpacing.lg),
            _buildOrdersTable(ordersAsync),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return AppPageHeader(
      title: 'Orders',
      subtitle: 'Review, accept and manage customer orders',
      actions: [
        Tooltip(
          message: DateFormat('dd MMM yyyy').format(DateTime.now()),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: AppSpacing.sm),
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
        ),
        OutlinedButton.icon(
          onPressed: () => ref.invalidate(adminOrdersProvider),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Refresh'),
        ),
      ],
    );
  }

  Widget _buildStatsCards(AsyncValue<List<OrderModel>> ordersAsync) {
    final orders = ordersAsync.value ?? [];
    final totalOrders = orders.length;
    final pendingOrders =
        orders.where((o) => o.status == OrderStatus.pending).length;
    final onTheWay = orders
        .where((o) =>
            o.status == OrderStatus.preparing || o.status == OrderStatus.ready)
        .length;
    final delivered =
        orders.where((o) => o.status == OrderStatus.delivered).length;
    final cancelled =
        orders.where((o) => o.status == OrderStatus.cancelled).length;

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
          label: 'Pending',
          value: pendingOrders.toString(),
          icon: Icons.pending_outlined,
          color: AppColors.warning,
        ),
        AppStatCard(
          label: 'On The Way',
          value: onTheWay.toString(),
          icon: Icons.local_shipping_outlined,
          color: AppColors.accent,
        ),
        AppStatCard(
          label: 'Delivered',
          value: delivered.toString(),
          icon: Icons.check_circle_outline,
          color: AppColors.success,
        ),
        AppStatCard(
          label: 'Cancelled',
          value: cancelled.toString(),
          icon: Icons.cancel_outlined,
          color: AppColors.error,
        ),
      ],
    );
  }

  /// Outlined 44px box shared by the toolbar dropdowns, matching
  /// [ScheduleNameFilter] and the search field height.
  Widget _filterBox({required Widget child, IconData? icon}) {
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 12, right: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: AppColors.textTertiary),
            const SizedBox(width: AppSpacing.sm),
          ],
          DropdownButtonHideUnderline(child: child),
        ],
      ),
    );
  }

  static const TextStyle _dropdownTextStyle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const Widget _dropdownIcon = Padding(
    padding: EdgeInsets.only(left: 4),
    child: Icon(
      Icons.keyboard_arrow_down_rounded,
      size: 20,
      color: AppColors.textTertiary,
    ),
  );

  Widget _buildFiltersRow() {
    final searchField = AppSearchField(
      onChanged: (value) => setState(() => _searchQuery = value),
      hintText: 'Search by Order ID or Customer',
    );

    final filterControls = [
      _filterBox(
        icon: Icons.hub_outlined,
        child: Consumer(
          builder: (context, ref, child) {
            final hubsAsync = ref.watch(hubsStreamProvider);
            return hubsAsync.when(
              data: (hubs) {
                final hubNames = [
                  'All HUBs',
                  ...hubs.map((h) => h.name).toList(),
                ];
                final validValue = hubNames.contains(_selectedHub)
                    ? _selectedHub
                    : 'All HUBs';
                return DropdownButton<String>(
                  value: validValue,
                  underline: const SizedBox(),
                  isDense: true,
                  icon: _dropdownIcon,
                  borderRadius: AppRadius.mdAll,
                  style: _dropdownTextStyle,
                  items: hubNames.map((hub) {
                    return DropdownMenuItem(
                      value: hub,
                      child: Text(hub, style: _dropdownTextStyle),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedHub = value!),
                );
              },
              loading: () => DropdownButton<String>(
                value: 'All HUBs',
                underline: const SizedBox(),
                isDense: true,
                icon: _dropdownIcon,
                style: _dropdownTextStyle,
                items: const [
                  DropdownMenuItem(
                    value: 'All HUBs',
                    child: Text('Loading...', style: _dropdownTextStyle),
                  ),
                ],
                onChanged: null,
              ),
              error: (_, __) => DropdownButton<String>(
                value: 'All HUBs',
                underline: const SizedBox(),
                isDense: true,
                icon: _dropdownIcon,
                style: _dropdownTextStyle,
                items: const [
                  DropdownMenuItem(
                    value: 'All HUBs',
                    child: Text('Error', style: _dropdownTextStyle),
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
            ...(ref.watch(adminOrdersProvider).valueOrNull ?? const <OrderModel>[]),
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
        icon: Icons.flag_outlined,
        child: DropdownButton<String>(
          value: _selectedStatus == 'all'
              ? 'All Statuses'
              : _selectedStatus.substring(0, 1).toUpperCase() +
                  _selectedStatus.substring(1),
          underline: const SizedBox(),
          isDense: true,
          icon: _dropdownIcon,
          borderRadius: AppRadius.mdAll,
          style: _dropdownTextStyle,
          items: [
            'All Statuses',
            'Pending',
            'Confirmed',
            'Preparing',
            'Ready',
            'Delivered',
            'Cancelled',
          ].map((status) {
            return DropdownMenuItem(
              value: status,
              child: Text(status, style: _dropdownTextStyle),
            );
          }).toList(),
          onChanged: (value) => setState(() => _selectedStatus =
              value == 'All Statuses' ? 'all' : value!.toLowerCase()),
        ),
      ),
      _filterBox(
        icon: Icons.date_range_outlined,
        child: DropdownButton<String>(
          value: _selectedDateFilter,
          underline: const SizedBox(),
          isDense: true,
          icon: _dropdownIcon,
          borderRadius: AppRadius.mdAll,
          style: _dropdownTextStyle,
          items: [
            'This Week',
            'This Month',
            'This Quarter',
            'This Year',
            'Custom',
          ].map((filter) {
            return DropdownMenuItem(
              value: filter,
              child: Text(filter, style: _dropdownTextStyle),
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
        Material(
          color: AppColors.infoSoft,
          borderRadius: AppRadius.mdAll,
          child: InkWell(
            onTap: () => _showDateRangePicker(),
            borderRadius: AppRadius.mdAll,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.date_range,
                    size: 16,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${DateFormat('dd MMM').format(_startDate!)} - ${DateFormat('dd MMM yyyy').format(_endDate!)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.info,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: AppColors.info,
                  ),
                ],
              ),
            ),
          ),
        ),
    ];

    return AppToolbar(
      search: searchField,
      searchMaxWidth: 380,
      // Below this width the four dropdowns don't fit beside the search box,
      // so the search field goes full width with the filters wrapping below.
      breakpoint: 1000,
      filters: filterControls,
    );
  }

  Widget _buildOrdersTable(AsyncValue<List<OrderModel>> ordersAsync) {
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AppDataTable<OrderModel>(
              items: paginatedOrders,
              shrinkWrap: true,
              minTableWidth: 920,
              rowHeight: 64,
              mobileCardBuilder: (context, order) => _buildOrderCard(order),
              columns: [
                AppTableColumn<OrderModel>(
                  label: 'Order ID',
                  width: 120,
                  cellBuilder: (context, order) => _orderIdText(order),
                ),
                AppTableColumn<OrderModel>(
                  label: 'Customer',
                  flex: 3,
                  cellBuilder: (context, order) => _twoLineCell(
                    order.customerName,
                    order.apartmentName,
                  ),
                ),
                AppTableColumn<OrderModel>(
                  label: 'Schedule / Delivery',
                  flex: 3,
                  cellBuilder: (context, order) => _twoLineCell(
                    _scheduleInfo(order),
                    _deliveryInfo(order),
                  ),
                ),
                AppTableColumn<OrderModel>(
                  label: 'HUB',
                  flex: 2,
                  cellBuilder: (context, order) => Text(
                    order.hubName ?? 'N/A',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                AppTableColumn<OrderModel>(
                  label: 'Amount (₹)',
                  width: 110,
                  alignment: Alignment.centerRight,
                  cellBuilder: (context, order) => Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.lg),
                    child: _amountText(order),
                  ),
                ),
                AppTableColumn<OrderModel>(
                  label: 'Status',
                  width: 140,
                  cellBuilder: (context, order) => _statusBadge(order),
                ),
                AppTableColumn<OrderModel>(
                  label: 'Actions',
                  width: 218,
                  isActions: true,
                  cellBuilder: (context, order) => Wrap(
                    spacing: 2,
                    runSpacing: 2,
                    children: _buildActionButtons(order, buttonSize: 34),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _buildPaginationControls(filteredOrders.length, totalPages),
          ],
        );
      },
      loading: () => const AppLoadingState(message: 'Loading orders...'),
      error: (error, stack) => const AppErrorState(
        title: 'Unable to load orders',
        message: 'Please try again.',
      ),
    );
  }

  String _scheduleInfo(OrderModel order) =>
      order.scheduleName ?? order.scheduleId ?? 'N/A';

  String _deliveryInfo(OrderModel order) => order.deliveryDate != null
      ? '${DateFormat('dd MMM').format(order.deliveryDate!)}${order.deliveryTimeSlot != null ? ', ${order.deliveryTimeSlot}' : ''}'
      : 'N/A';

  Widget _orderIdText(OrderModel order) {
    final orderId = order.id.substring(0, 8).toUpperCase();
    return Text(
      'ORD$orderId',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.info,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }

  Widget _amountText(OrderModel order) {
    return Text(
      '₹${order.totalAmount.toStringAsFixed(2)}',
      maxLines: 1,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }

  Widget _statusBadge(OrderModel order) {
    return AppStatusBadge(
      label: order.status.displayName,
      tone: adminOrderStatusTone(order.status),
    );
  }

  Widget _twoLineCell(String primary, String secondary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          primary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          secondary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );
  }

  /// Phone / narrow-pane layout: one card per order.
  Widget _buildOrderCard(OrderModel order) {
    Widget meta(IconData icon, String text) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.textMuted),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: _orderIdText(order)),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(child: _statusBadge(order)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.customerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            order.apartmentName,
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
                    const SizedBox(width: AppSpacing.md),
                    _amountText(order),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                meta(Icons.event_note_outlined, _scheduleInfo(order)),
                meta(Icons.local_shipping_outlined, _deliveryInfo(order)),
                meta(Icons.hub_outlined, order.hubName ?? 'N/A'),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 2,
              runSpacing: 2,
              children: _buildActionButtons(order, buttonSize: 40),
            ),
          ),
        ],
      ),
    );
  }

  /// Row actions, shared by the desktop table and the phone cards so both
  /// call exactly the same handlers.
  List<Widget> _buildActionButtons(OrderModel order, {required double buttonSize}) {
    Widget action({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
      Color? color,
    }) {
      return IconButton(
        icon: Icon(icon, size: 20, color: onPressed == null ? null : color),
        onPressed: onPressed,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tightFor(
          width: buttonSize,
          height: buttonSize,
        ),
        style: IconButton.styleFrom(
          disabledForegroundColor: AppColors.textMuted.withValues(alpha: 0.6),
        ),
      );
    }

    return [
      action(
        icon: Icons.sync,
        tooltip: 'Sync Order & Bill',
        onPressed: () => _syncOrderAndBill(order),
        color: AppColors.purple,
      ),
      action(
        icon: Icons.visibility_outlined,
        tooltip: 'View',
        onPressed: () => _showOrderDetails(order),
        color: AppColors.info,
      ),
      if (_canRevertToConfirmed(order))
        action(
          icon: Icons.settings_backup_restore,
          tooltip: 'Revert to Confirmed',
          onPressed: () => _showRevertToConfirmedDialog(order),
          color: AppColors.accent,
        ),
      // Edit button - available for pending and confirmed orders
      if (order.status == OrderStatus.pending ||
          order.status == OrderStatus.confirmed)
        action(
          icon: Icons.edit_outlined,
          tooltip: 'Edit Order',
          onPressed: () => _showEditOrderDialog(order),
          color: AppColors.textSecondary,
        ),
      if (order.status == OrderStatus.pending) ...[
        action(
          icon: Icons.check_circle_outline,
          tooltip: 'Accept',
          onPressed: () => _acceptOrder(order),
          color: AppColors.success,
        ),
        action(
          icon: Icons.cancel_outlined,
          tooltip: 'Reject',
          onPressed: () => _rejectOrder(order),
          color: AppColors.error,
        ),
      ] else if (order.status == OrderStatus.confirmed) ...[
        action(
          icon: Icons.check_circle,
          tooltip: 'Already Accepted',
          onPressed: null,
        ),
        action(
          icon: Icons.cancel_outlined,
          tooltip: 'Cannot Reject',
          onPressed: null,
        ),
      ] else ...[
        action(
          icon: Icons.more_vert,
          tooltip: 'More',
          onPressed: () => _showOrderMenu(order),
          color: AppColors.textSecondary,
        ),
      ],
    ];
  }

  Widget _buildPaginationControls(int totalItems, int totalPages) {
    // Wrap instead of Row: identical when there's room for both pieces on
    // one line, but drops to a second line on very narrow screens instead
    // of overflowing.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Text(
          'Showing ${(_currentPage - 1) * _itemsPerPage + 1}-${(_currentPage * _itemsPerPage).clamp(0, totalItems)} of $totalItems',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (totalPages > 1)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.outlined(
                icon: const Icon(Icons.chevron_left, size: 20),
                tooltip: 'Previous page',
                onPressed: _currentPage > 1
                    ? () => setState(() => _currentPage--)
                    : null,
                style: IconButton.styleFrom(
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size(36, 36),
                ),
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
                icon: const Icon(Icons.chevron_right, size: 20),
                tooltip: 'Next page',
                onPressed: _currentPage < totalPages
                    ? () => setState(() => _currentPage++)
                    : null,
                style: IconButton.styleFrom(
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size(36, 36),
                ),
              ),
            ],
          ),
      ],
    );
  }
  List<OrderModel> _filterOrders(List<OrderModel> orders) {
    var filtered = orders;

    // Apply hub filter
    if (_selectedHub != 'All HUBs') {
      filtered = filtered.where((order) {
        return order.hubName == _selectedHub;
      }).toList();
    }

    // Apply schedule name filter
    filtered = ScheduleFilter.apply(filtered, _selectedSchedule);

    // Apply status filter
    if (_selectedStatus != 'all') {
      filtered = filtered
          .where((order) => order.status.name == _selectedStatus)
          .toList();
    }

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((order) {
        return order.customerName.toLowerCase().contains(query) ||
            order.id.toLowerCase().contains(query);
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
        title: 'No orders found',
        message: 'Try a different search, schedule, status or date range.',
        icon: Icons.receipt_long_outlined,
      ),
    );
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

  bool _canRevertToConfirmed(OrderModel order) =>
      OrderRecoveryEligibility.blockedReason(order) == null &&
      OrderRecoveryEligibility.hasDownstreamState(order);


  Future<void> _showRevertToConfirmedDialog(OrderModel order) async {
    final reasonController = TextEditingController();
    final packedItems = order.items.where((i) => i.packedQuantity > 0).length;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (context, setDialogState) => AppDialog(
            title: 'Revert to Confirmed',
            subtitle: order.customerName,
            icon: Icons.settings_backup_restore,
            iconTone: AppTone.warning,
            maxWidth: 520,
            onClose: () => Navigator.pop(dialogContext),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final text = reasonController.text.trim();
                  if (text.isEmpty) {
                    setDialogState(() => error = 'Please enter a reason');
                    return;
                  }
                  Navigator.pop(dialogContext, text);
                },
                child: const Text('Revert to Confirmed'),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order ${order.id}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        order.customerName,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Current status: ${order.status.displayName}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          const Text(
                            'Target status: Confirmed',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.info,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Packing, packaging/delivery IDs and ready timestamps '
                  'for THIS order will be cleared, packed quantities '
                  'reset ($packedItems item(s) packed), and its bill '
                  'returned to draft with the ordered amounts. '
                  'Items, prices, customer details and payment data are '
                  "kept, and a full snapshot is saved to the order's "
                  'audit trail. Other orders are not touched.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                if (order.status == OrderStatus.in_transit) ...[
                  _calloutBox(
                    'This order is out for delivery. Make sure the '
                    'delivery person is told it was recalled.',
                    AppTone.error,
                    Icons.error_outline,
                    bold: true,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                _calloutBox(
                  'Messages already sent (e.g. WhatsApp) cannot be '
                  'recalled.',
                  AppTone.warning,
                  Icons.info_outline,
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Reason (required)',
                    border: const OutlineInputBorder(),
                    errorText: error,
                  ),
                  onChanged: (_) {
                    if (error != null) setDialogState(() => error = null);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
    reasonController.dispose();
    if (reason == null || !mounted) return;
    await _revertToConfirmed(order, reason);
  }

  Widget _calloutBox(
    String text,
    AppTone tone,
    IconData icon, {
    bool bold = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tone.foreground),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: tone.foreground,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _revertToConfirmed(OrderModel order, String reason) async {
    if (_isReverting) return;
    setState(() => _isReverting = true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Reverting order...'),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    String? message;
    var success = false;
    try {
      final admin = ref.read(currentUserProvider).valueOrNull?.id ?? 'admin';
      final result = await OrderRecoveryService().revertToConfirmed(
        orderId: order.id,
        operationId: '${DateTime.now().microsecondsSinceEpoch}',
        revertedBy: admin,
        reason: reason,
      );
      success = true;
      message = 'Order reverted to Confirmed. '
          '${result.billsReset} bill(s) reset to draft.';
      AppLogger.info(
          'Order ${order.id} reverted to confirmed from ${result.previousStatus}');
    } on PackingException catch (e) {
      message = e.message;
    } catch (e) {
      AppLogger.error('Failed to revert order ${order.id}', e);
      message = 'Unable to revert this order. Nothing was changed '
          'unless a verification warning was shown; check the order and retry.';
    } finally {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        setState(() => _isReverting = false);
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? ''),
        backgroundColor: success ? AppColors.success : AppColors.error,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<void> _syncOrderAndBill(OrderModel order) async {
    try {
      final billService = BillService();

      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Syncing order and bill...'),
                ],
              ),
            ),
          ),
        ),
      );

      // Get bill for this order
      final bill = await billService.getBillByOrderId(order.id);

      // Close loading
      if (mounted) Navigator.pop(context);

      if (bill == null) {
        // No bill exists
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.warning, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No bill found for this order. Bill will be created when order is packed.',
                    ),
                  ),
                ],
              ),
              backgroundColor: AppColors.warning,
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
      for (var orderItem in order.items) {
        final billItem = bill.items.cast<BillItemModel?>().firstWhere(
              (bi) => bi?.productId == orderItem.productId,
              orElse: () => null,
            );

        if (billItem == null) {
          mismatches.add('${orderItem.productName}: Missing in bill');
          hasDiscrepancy = true;
        } else {
          final billQty = billItem.actualQuantity ?? billItem.orderedQuantity;
          if ((billQty - orderItem.quantity).abs() > 0.01) {
            mismatches.add(
                '${orderItem.productName}: Bill shows $billQty ${orderItem.unit}, Order has ${orderItem.quantity} ${orderItem.unit}');
            hasDiscrepancy = true;
          }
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
                  Text('Order and bill are in sync'),
                ],
              ),
              backgroundColor: AppColors.success,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        // Show mismatches
        if (mounted) {
          final shouldFix = await showDialog<bool>(
            context: context,
            builder: (context) => AppDialog(
              title: 'Sync Issues Found',
              icon: Icons.warning_amber_rounded,
              iconTone: AppTone.warning,
              maxWidth: 520,
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Fix & Sync'),
                ),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Found ${mismatches.length} mismatch(es):',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: AppRadius.mdAll,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...mismatches.map((m) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '• ',
                                    style: TextStyle(color: AppColors.warning),
                                  ),
                                  Expanded(
                                    child: Text(
                                      m,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const Text(
                    'Update bill to match order?',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );

          if (shouldFix == true) {
            // Only draft bills are re-derived from the order. Final bills
            // are immutable snapshots and are returned unchanged.
            await billService.syncDraftBillWithOrder(
              orderId: order.id,
              updatedBy: 'admin',
            );

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.white),
                      SizedBox(width: 12),
                      Text('Bill updated successfully'),
                    ],
                  ),
                  backgroundColor: AppColors.success,
                ),
              );
            }
          }
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading if still open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sync failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showOrderDetails(OrderModel order) {
    showDialog(
      context: context,
      builder: (context) => OrderDetailsDialog(order: order),
    );
  }

  void _showEditOrderDialog(OrderModel order) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => EditOrderDialog(order: order),
    );

    if (result == true && mounted) {
      // Refresh orders after successful edit
      ref.invalidate(adminOrdersProvider);
    }
  }


  void _showOrderMenu(OrderModel order) {
    // Show order menu
  }

  Future<void> _acceptOrder(OrderModel order) async {
    try {
      final orderRef =
          FirebaseFirestore.instance.collection('orders').doc(order.id);
      await orderRef.update({
        'status': 'confirmed',
        'confirmedAt': Timestamp.fromDate(DateTime.now()),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order accepted successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error accepting order: $e')),
        );
      }
    }
  }

  Future<void> _rejectOrder(OrderModel order) async {
    try {
      final orderRef =
          FirebaseFirestore.instance.collection('orders').doc(order.id);
      await orderRef.update({
        'status': 'cancelled',
        'cancelledAt': Timestamp.fromDate(DateTime.now()),
        'cancellationReason': 'Rejected by admin',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order rejected successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error rejecting order: $e')),
        );
      }
    }
  }
}
