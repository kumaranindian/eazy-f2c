import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:f2c/core/shared/logger/app_logger.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/admin/presentation/widgets/order_details_dialog.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/admin/presentation/widgets/schedule_name_filter.dart';
import 'package:f2c/features/admin/utils/schedule_filter.dart';

// Provider for ready orders (ready for pickup)
final readyOrdersProvider = StreamProvider.autoDispose<List<OrderModel>>((ref) {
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

// Provider for in transit orders
final inTransitOrdersProvider = StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('status', isEqualTo: 'in_transit')
      .where('isDeleted', isEqualTo: false)
      .orderBy('deliveryDate', descending: false)
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();
  });
});

// Provider for delivered orders
final deliveredOrdersProvider = StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('status', isEqualTo: 'delivered')
      .where('isDeleted', isEqualTo: false)
      .orderBy('deliveredAt', descending: true)
      .limit(50)
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();
  });
});

// Provider for pending orders (confirmed but not yet packed)
final pendingOrdersProvider = StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('status', isEqualTo: 'confirmed')
      .where('isDeleted', isEqualTo: false)
      .orderBy('createdAt', descending: false)
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();
  });
});

// Provider for cancelled orders
final cancelledOrdersProvider = StreamProvider.autoDispose<List<OrderModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('orders')
      .where('status', isEqualTo: 'cancelled')
      .where('isDeleted', isEqualTo: false)
      .orderBy('cancelledAt', descending: true)
      .limit(50)
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();
  });
});

class AdminDeliveryPage extends ConsumerStatefulWidget {
  const AdminDeliveryPage({super.key});

  @override
  ConsumerState<AdminDeliveryPage> createState() => _AdminDeliveryPageState();
}

class _AdminDeliveryPageState extends ConsumerState<AdminDeliveryPage> {
  String _searchQuery = '';
  String _selectedHub = 'All Hubs';
  String? _selectedSchedule;
  String _selectedStatus = 'Ready for Pickup';
  String _selectedDateFilter = 'This Week';
  DateTime? _startDate;
  DateTime? _endDate;
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _applyDateFilter('All Time');
  }

  void _applyDateFilter(String filter) {
    final now = DateTime.now();
    setState(() {
      _selectedDateFilter = filter;

      switch (filter) {
        case 'All Time':
          _startDate = null;
          _endDate = null;
          break;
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
    final readyOrdersAsync = ref.watch(readyOrdersProvider);
    final inTransitOrdersAsync = ref.watch(inTransitOrdersProvider);
    final deliveredOrdersAsync = ref.watch(deliveredOrdersProvider);
    final pendingOrdersAsync = ref.watch(pendingOrdersProvider);
    final cancelledOrdersAsync = ref.watch(cancelledOrdersProvider);

    // The whole tab is one scroll view at every width: the table is paginated
    // (10 rows per page), so laying it out with shrinkWrap is cheap, and on
    // phones it avoids squeezing the list into whatever height is left under
    // the header, stats and filters.
    return Scaffold(
      backgroundColor: AppColors.background,
      body: AppPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            SizedBox(height: context.sectionGap),
            _buildStatsCards(readyOrdersAsync, inTransitOrdersAsync, deliveredOrdersAsync, pendingOrdersAsync, cancelledOrdersAsync),
            SizedBox(height: context.sectionGap),
            _buildFiltersRow(),
            const SizedBox(height: AppSpacing.lg),
            _buildDeliveriesTable(readyOrdersAsync, inTransitOrdersAsync, deliveredOrdersAsync),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return AppPageHeader(
      title: 'Deliveries',
      subtitle: 'Track orders from pickup to doorstep and collect payments.',
      breadcrumbs: const ['Dashboard', 'Deliveries'],
      actions: [
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text(DateFormat('dd MMM yyyy').format(DateTime.now())),
        ),
        ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Create Delivery'),
        ),
      ],
    );
  }

  Widget _buildStatsCards(
    AsyncValue<List<OrderModel>> readyOrders,
    AsyncValue<List<OrderModel>> inTransitOrders,
    AsyncValue<List<OrderModel>> deliveredOrders,
    AsyncValue<List<OrderModel>> pendingOrders,
    AsyncValue<List<OrderModel>> cancelledOrders,
  ) {
    final totalDeliveries = (readyOrders.value?.length ?? 0) + (inTransitOrders.value?.length ?? 0) + (deliveredOrders.value?.length ?? 0);
    final ready = readyOrders.value?.length ?? 0;
    final inTransit = inTransitOrders.value?.length ?? 0;
    final delivered = deliveredOrders.value?.length ?? 0;
    final pending = pendingOrders.value?.length ?? 0;
    final failedCancelled = cancelledOrders.value?.length ?? 0;

    return AppStatGrid(
      minTileWidth: 170,
      children: [
        _buildStatCard(
          'Total Deliveries',
          totalDeliveries.toString(),
          Icons.local_shipping_outlined,
          AppColors.primary,
        ),
        _buildStatCard(
          'Ready for Pickup',
          ready.toString(),
          Icons.inventory_2_outlined,
          AppColors.info,
        ),
        _buildStatCard(
          'In Transit',
          inTransit.toString(),
          Icons.route_outlined,
          AppColors.purple,
        ),
        _buildStatCard(
          'Delivered',
          delivered.toString(),
          Icons.check_circle_outline,
          AppColors.success,
        ),
        _buildStatCard(
          'Pending',
          pending.toString(),
          Icons.pending_outlined,
          AppColors.warning,
        ),
        _buildStatCard(
          'Failed / Cancelled',
          failedCancelled.toString(),
          Icons.cancel_outlined,
          AppColors.error,
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return AppStatCard(
      label: title,
      value: value,
      icon: icon,
      color: color,
    );
  }

  /// Bordered box shared by the toolbar dropdowns so they line up with
  /// [ScheduleNameFilter].
  Widget _buildFilterBox({required Widget child, Color? borderColor, Color? color}) {
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 12, right: 8),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor ?? AppColors.borderStrong),
        borderRadius: AppRadius.mdAll,
        color: color ?? AppColors.surface,
      ),
      child: Center(widthFactor: 1, child: child),
    );
  }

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
      hintText: 'Search by Delivery ID, Order ID or Customer',
    );

    const dropdownTextStyle = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: AppColors.textPrimary);

    final filterControls = [
      _buildFilterBox(
        child: Consumer(
          builder: (context, ref, child) {
            final hubsAsync = ref.watch(hubsStreamProvider);
            return hubsAsync.when(
              data: (hubs) {
                final hubNames = ['All Hubs', ...hubs.map((h) => h.name).toList()];
                final validValue = hubNames.contains(_selectedHub) ? _selectedHub : 'All Hubs';
                return DropdownButton<String>(
                  value: validValue,
                  underline: const SizedBox(),
                  icon: _dropdownIcon,
                  isDense: true,
                  style: dropdownTextStyle,
                  items: hubNames.map((hub) {
                    return DropdownMenuItem(value: hub, child: Text(hub, style: const TextStyle(fontSize: 13)));
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedHub = value!),
                );
              },
              loading: () => DropdownButton<String>(
                value: 'All Hubs',
                underline: const SizedBox(),
                icon: _dropdownIcon,
                isDense: true,
                style: dropdownTextStyle,
                items: const [
                  DropdownMenuItem(value: 'All Hubs', child: Text('Loading...', style: TextStyle(fontSize: 13))),
                ],
                onChanged: null,
              ),
              error: (_, __) => DropdownButton<String>(
                value: 'All Hubs',
                underline: const SizedBox(),
                icon: _dropdownIcon,
                isDense: true,
                style: dropdownTextStyle,
                items: const [
                  DropdownMenuItem(value: 'All Hubs', child: Text('Error', style: TextStyle(fontSize: 13))),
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
            ...(ref.watch(readyOrdersProvider).valueOrNull ?? const <OrderModel>[]),
            ...(ref.watch(inTransitOrdersProvider).valueOrNull ?? const <OrderModel>[]),
            ...(ref.watch(deliveredOrdersProvider).valueOrNull ?? const <OrderModel>[]),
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
      _buildFilterBox(
        child: DropdownButton<String>(
          value: _selectedStatus,
          underline: const SizedBox(),
          icon: _dropdownIcon,
          isDense: true,
          style: dropdownTextStyle,
          items: ['All Statuses', 'Ready for Pickup', 'In Transit', 'Delivered'].map((status) {
            return DropdownMenuItem(value: status, child: Text(status, style: const TextStyle(fontSize: 13)));
          }).toList(),
          onChanged: (value) => setState(() => _selectedStatus = value!),
        ),
      ),
      _buildFilterBox(
        child: DropdownButton<String>(
          value: _selectedDateFilter,
          underline: const SizedBox(),
          icon: _dropdownIcon,
          isDense: true,
          style: dropdownTextStyle,
          items: ['All Time', 'This Week', 'This Month', 'This Quarter', 'This Year', 'Custom'].map((filter) {
            return DropdownMenuItem(value: filter, child: Text(filter, style: const TextStyle(fontSize: 13)));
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
      if (_selectedDateFilter == 'Custom' && _startDate != null && _endDate != null)
        _buildFilterBox(
          borderColor: AppColors.primary,
          color: AppColors.primarySubtle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.date_range, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                '${DateFormat('dd MMM').format(_startDate!)} - ${DateFormat('dd MMM yyyy').format(_endDate!)}',
                style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => _showDateRangePicker(),
                child: const Icon(Icons.edit_outlined, size: 14, color: AppColors.primary),
              ),
            ],
          ),
        ),
    ];

    final filterButton = OutlinedButton.icon(
      onPressed: () {},
      icon: const Icon(Icons.filter_list, size: 18),
      label: const Text('Filter'),
    );

    // Below ~1000px the dropdowns (hub, schedule, status, date) + search field
    // don't fit on one line without squeezing the search box, so the toolbar
    // stacks the search above a wrapping row of filter controls.
    return AppToolbar(
      breakpoint: 1000,
      searchMaxWidth: 380,
      search: searchField,
      filters: filterControls,
      trailing: [filterButton],
    );
  }

  Widget _buildDeliveriesTable(
    AsyncValue<List<OrderModel>> readyOrdersAsync,
    AsyncValue<List<OrderModel>> inTransitOrdersAsync,
    AsyncValue<List<OrderModel>> deliveredOrdersAsync,
  ) {
    return readyOrdersAsync.when(
      data: (readyOrders) {
        return inTransitOrdersAsync.when(
          data: (inTransitOrders) {
            return deliveredOrdersAsync.when(
              data: (deliveredOrders) {
                final allOrders = [...readyOrders, ...inTransitOrders, ...deliveredOrders];
                final filteredOrders = _filterOrders(allOrders);

                if (filteredOrders.isEmpty) {
                  return _buildEmptyState();
                }

                final totalPages = (filteredOrders.length / _itemsPerPage).ceil();
                final startIndex = (_currentPage - 1) * _itemsPerPage;
                final endIndex = (startIndex + _itemsPerPage).clamp(0, filteredOrders.length);
                final paginatedOrders = filteredOrders.sublist(startIndex, endIndex);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppDataTable<OrderModel>(
                      items: paginatedOrders,
                      shrinkWrap: true,
                      minTableWidth: 1080,
                      cardBreakpoint: 760,
                      rowHeight: 60,
                      columns: _buildTableColumns(),
                      mobileCardBuilder: (context, order) => _buildMobileCard(order),
                    ),
                    _buildPaginationControls(filteredOrders.length, totalPages),
                  ],
                );
              },
              loading: () => _buildLoadingState(),
              error: (error, stack) => _buildErrorState(),
            );
          },
          loading: () => _buildLoadingState(),
          error: (error, stack) => _buildErrorState(),
        );
      },
      loading: () => _buildLoadingState(),
      error: (error, stack) => _buildErrorState(),
    );
  }

  Widget _buildLoadingState() {
    return const AppSurface(
      child: SizedBox(height: 240, child: AppLoadingState()),
    );
  }

  Widget _buildErrorState() {
    return const AppSurface(
      child: AppErrorState(
        title: 'Unable to load delivery orders',
        message: 'Please try again.',
      ),
    );
  }

  // ---------------------------------------------------------------- row data

  // Use stored deliveryId if available, otherwise generate on-the-fly
  String _dlvIdOf(OrderModel order) => order.deliveryId ?? 'DLV${order.id.substring(0, 8).toUpperCase()}';

  String _orderIdOf(OrderModel order) => 'ORD${order.id.substring(0, 8).toUpperCase()}';

  String _scheduleInfoOf(OrderModel order) => order.scheduleName ?? order.scheduleId ?? 'N/A';

  String _hubInfoOf(OrderModel order) => order.hubName ?? 'N/A';

  String _deliveryInfoOf(OrderModel order) => order.deliveryDate != null
      ? '${DateFormat('dd MMM').format(order.deliveryDate!)}${order.deliveryTimeSlot != null ? ', ${order.deliveryTimeSlot}' : ''}'
      : 'N/A';

  List<AppTableColumn<OrderModel>> _buildTableColumns() {
    return [
      AppTableColumn(
        label: 'Dlv ID',
        flex: 3,
        cellBuilder: (context, order) => _buildCell(_dlvIdOf(order), color: AppColors.primary),
      ),
      AppTableColumn(
        label: 'Order ID',
        flex: 3,
        cellBuilder: (context, order) => _buildCell(_orderIdOf(order), color: AppColors.info),
      ),
      AppTableColumn(
        label: 'Customer',
        flex: 4,
        cellBuilder: (context, order) => _buildCell(order.customerName, emphasize: true),
      ),
      AppTableColumn(
        label: 'Schedule',
        flex: 3,
        cellBuilder: (context, order) => _buildCell(_scheduleInfoOf(order)),
      ),
      AppTableColumn(
        label: 'Hub',
        flex: 2,
        cellBuilder: (context, order) => _buildCell(_hubInfoOf(order)),
      ),
      AppTableColumn(
        label: 'Delivery',
        flex: 3,
        cellBuilder: (context, order) => _buildCell(_deliveryInfoOf(order)),
      ),
      AppTableColumn(
        label: 'Status',
        flex: 3,
        cellBuilder: (context, order) => _buildStatusCell(order),
      ),
      AppTableColumn(
        label: 'Payment',
        flex: 2,
        cellBuilder: (context, order) => _buildPaymentCell(order),
      ),
      AppTableColumn(
        label: 'Actions',
        width: 236,
        isActions: true,
        alignment: Alignment.centerRight,
        cellBuilder: (context, order) => _buildActionsCell(order),
      ),
    ];
  }

  Widget _buildCell(String text, {Color? color, bool emphasize = false}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        color: color ?? AppColors.textPrimary,
        fontWeight: color != null || emphasize ? FontWeight.w600 : FontWeight.w400,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildStatusCell(OrderModel order) {
    final isDelivered = order.status == OrderStatus.delivered;
    return AppStatusBadge(
      label: isDelivered ? 'Delivered' : 'In Transit',
      tone: isDelivered ? AppTone.success : AppTone.purple,
    );
  }

  Widget _buildPaymentCell(OrderModel order) {
    final status = order.paymentStatus;
    if (status == null || status.isEmpty) {
      return const Text('—', style: TextStyle(color: AppColors.textMuted));
    }
    final normalized = status.toLowerCase();
    final tone = switch (normalized) {
      'completed' || 'paid' => AppTone.success,
      'pending' => AppTone.warning,
      'failed' => AppTone.error,
      _ => AppTone.neutral,
    };
    final label = '${status[0].toUpperCase()}${status.substring(1)}';
    return AppStatusBadge(label: label, tone: tone);
  }

  Widget _buildActionsCell(OrderModel order) {
    final isReady = order.status == OrderStatus.ready;
    final isInTransit = order.status == OrderStatus.in_transit;
    final isDelivered = order.status == OrderStatus.delivered;

    final compactButtonStyle = ElevatedButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isReady)
          ElevatedButton.icon(
            onPressed: () => _markAsInTransit(order),
            style: compactButtonStyle,
            icon: const Icon(Icons.local_shipping_outlined, size: 16),
            label: const Text('Start Delivery'),
          )
        else if (isInTransit)
          ElevatedButton.icon(
            onPressed: () => _markAsDelivered(order),
            style: compactButtonStyle,
            icon: const Icon(Icons.check, size: 16),
            label: const Text('Deliver'),
          )
        else if (isDelivered)
          const Icon(Icons.check_circle, size: 20, color: AppColors.success),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          icon: const Icon(Icons.visibility_outlined, size: 20),
          color: AppColors.textSecondary,
          onPressed: () => _showOrderDetails(order),
          tooltip: 'View',
        ),
        IconButton(
          icon: const Icon(Icons.more_vert, size: 20),
          color: AppColors.textSecondary,
          onPressed: () {},
          tooltip: 'More',
        ),
      ],
    );
  }

  Widget _buildMobileCard(OrderModel order) {
    final theme = Theme.of(context);

    Widget infoLine(IconData icon, String label, String value) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.textTertiary),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 72,
              child: Text(label, style: theme.textTheme.bodySmall),
            ),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
              ),
            ),
          ],
        ),
      );
    }

    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
                      order.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_dlvIdOf(order)}  ·  ${_orderIdOf(order)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildStatusCell(order),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          infoLine(Icons.event_note_outlined, 'Schedule', _scheduleInfoOf(order)),
          infoLine(Icons.store_mall_directory_outlined, 'Hub', _hubInfoOf(order)),
          infoLine(Icons.schedule_outlined, 'Delivery', _deliveryInfoOf(order)),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(Icons.payments_outlined, size: 16, color: AppColors.textTertiary),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  width: 72,
                  child: Text('Payment', style: theme.textTheme.bodySmall),
                ),
                Flexible(child: _buildPaymentCell(order)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerRight,
            child: _buildActionsCell(order),
          ),
        ],
      ),
    );
  }

  Future<void> _markAsDelivered(OrderModel order) async {
    // Show payment collection dialog
    showDialog(
      context: context,
      builder: (context) => PaymentCollectionDialog(order: order),
    );
  }

  Widget _buildPaginationControls(int totalItems, int totalPages) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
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
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (totalPages > 1)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, size: 20),
                  tooltip: 'Previous page',
                  onPressed: _currentPage > 1
                      ? () => setState(() => _currentPage--)
                      : null,
                ),
                Text(
                  'Page $_currentPage of $totalPages',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, size: 20),
                  tooltip: 'Next page',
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
        if (_selectedStatus == 'Ready for Pickup') {
          return order.status == OrderStatus.ready;
        } else if (_selectedStatus == 'In Transit') {
          return order.status == OrderStatus.in_transit;
        } else if (_selectedStatus == 'Delivered') {
          return order.status == OrderStatus.delivered;
        }
        return false;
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
        final start = DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
        final end = DateTime(_endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);
        return dateOnly.isAfter(start.subtract(const Duration(days: 1))) &&
               dateOnly.isBefore(end.add(const Duration(days: 1)));
      }).toList();
    }

    return filtered;
  }

  Widget _buildEmptyState() {
    return const AppSurface(
      child: AppEmptyState(
        icon: Icons.local_shipping_outlined,
        title: 'No deliveries found',
        message: 'Try a different search, schedule, status or date range.',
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

  void _showOrderDetails(OrderModel order) {
    showDialog(
      context: context,
      builder: (context) => OrderDetailsDialog(order: order),
    );
  }

  Future<void> _markAsInTransit(OrderModel order) async {
    try {
      final orderRef = FirebaseFirestore.instance.collection('orders').doc(order.id);
      await orderRef.update({
        'status': 'in_transit',
        'inTransitAt': Timestamp.fromDate(DateTime.now()),
      });
      if (mounted) {
        // Change status filter to 'All Statuses' so the user can see the order in its new state
        setState(() => _selectedStatus = 'All Statuses');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order marked as in transit')),
        );
      }
    } catch (e) {
      AppLogger.error('Failed to mark order as in transit', e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update delivery status. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

// Payment Collection Dialog
class PaymentCollectionDialog extends StatefulWidget {
  final OrderModel order;

  const PaymentCollectionDialog({super.key, required this.order});

  @override
  State<PaymentCollectionDialog> createState() => _PaymentCollectionDialogState();
}

class _PaymentCollectionDialogState extends State<PaymentCollectionDialog> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _transactionIdController = TextEditingController();
  final TextEditingController _transactionReferenceController = TextEditingController();
  bool _isProcessing = false;
  String _selectedPaymentMethod = 'cash';
  String? _gpayId;
  String? _transactionScreenshot;

  @override
  void initState() {
    super.initState();
    _amountController.text = widget.order.totalAmount.toStringAsFixed(2);
    _loadGpayId();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _transactionIdController.dispose();
    _transactionReferenceController.dispose();
    super.dispose();
  }

  Future<void> _loadGpayId() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('payment')
          .get();

      if (doc.exists && mounted) {
        setState(() {
          _gpayId = doc.data()?['gpayId'];
        });
      }
    } catch (e) {
      AppLogger.error('Failed to load GPay ID', e);
    }
  }

  Future<void> _confirmDelivery() async {
    setState(() => _isProcessing = true);

    try {
      final orderRef = FirebaseFirestore.instance.collection('orders').doc(widget.order.id);

      final updateData = {
        'status': 'delivered',
        'deliveredAt': Timestamp.fromDate(DateTime.now()),
        'paymentStatus': 'completed',
        'paymentMethod': _selectedPaymentMethod,
      };

      // Add transaction details for GPay payments
      if (_selectedPaymentMethod == 'gpay') {
        if (_transactionIdController.text.trim().isNotEmpty) {
          updateData['transactionId'] = _transactionIdController.text.trim();
        }
        if (_transactionReferenceController.text.trim().isNotEmpty) {
          updateData['transactionReference'] = _transactionReferenceController.text.trim();
        }
        final screenshot = _transactionScreenshot;
        if (screenshot != null) {
          updateData['transactionScreenshot'] = screenshot;
        }
        updateData['transactionVerifiedAt'] = Timestamp.fromDate(DateTime.now());
        updateData['transactionVerifiedBy'] = 'Admin'; // TODO: Use actual admin name
      }

      await orderRef.update(updateData);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order delivered and payment collected successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      AppLogger.error('Failed to confirm delivery', e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to confirm delivery. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sectionLabelStyle = theme.textTheme.titleSmall;

    final cancelButton = OutlinedButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('Cancel'),
    );

    final confirmButton = ElevatedButton(
      onPressed: _isProcessing ? null : _confirmDelivery,
      child: _isProcessing
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text('Confirm Delivery'),
    );

    // AppDialog is a centred 500px dialog on wider screens and a full-screen
    // dialog (actions pinned at the bottom) on phones.
    return AppDialog(
      title: 'Collect Payment',
      icon: Icons.payments_outlined,
      maxWidth: 500,
      actions: [cancelButton, confirmButton],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow(
                  'Order ID',
                  'ORD${widget.order.id.substring(0, 8).toUpperCase()}',
                ),
                const SizedBox(height: 8),
                _buildDetailRow('Customer', widget.order.customerName),
                const SizedBox(height: 8),
                _buildDetailRow(
                  'Total Amount',
                  '₹${widget.order.totalAmount.toStringAsFixed(2)}',
                  valueStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Payment Method:', style: sectionLabelStyle),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Cash', style: TextStyle(fontSize: 14)),
                  value: 'cash',
                  groupValue: _selectedPaymentMethod,
                  onChanged: (value) => setState(() => _selectedPaymentMethod = value!),
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('GPay', style: TextStyle(fontSize: 14)),
                  value: 'gpay',
                  groupValue: _selectedPaymentMethod,
                  onChanged: (value) => setState(() => _selectedPaymentMethod = value!),
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_selectedPaymentMethod == 'gpay') ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  const Icon(Icons.qr_code_scanner, size: 64, color: AppColors.textMuted),
                  const SizedBox(height: 8),
                  Text('GPay Payment', style: sectionLabelStyle),
                  const SizedBox(height: 4),
                  if (_gpayId != null) ...[
                    Text(
                      'Pay to: $_gpayId',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: AppColors.primary),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    'Amount: ₹${widget.order.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Transaction Details', style: sectionLabelStyle),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _transactionIdController,
              decoration: const InputDecoration(
                labelText: 'Transaction ID (Optional)',
                hintText: 'e.g., TXN123456789',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _transactionReferenceController,
              decoration: const InputDecoration(
                labelText: 'Reference Number (Optional)',
                hintText: 'e.g., UPI Ref No',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                // TODO: Implement screenshot upload
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Screenshot upload coming soon')),
                );
              },
              icon: const Icon(Icons.upload_outlined, size: 18),
              label: const Text('Upload Payment Screenshot'),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Enter collected amount:', style: sectionLabelStyle),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              prefixText: '₹',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {TextStyle? valueStyle}) {
    return Row(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: valueStyle ?? Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}
