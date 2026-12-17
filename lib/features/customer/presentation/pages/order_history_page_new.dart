import 'package:flutter/material.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/farmer_group_header.dart';
import 'package:f2c/core/utils/image_url_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:f2c/features/customer/providers/customer_providers.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/presentation/widgets/bill_view_dialog.dart';
import 'package:f2c/features/customer/services/bill_service.dart';

// Provider for customer orders
final customerOrdersProvider =
    StreamProvider.autoDispose<List<OrderModel>>((ref) {
  final customerAsync = ref.watch(currentCustomerProvider);

  return customerAsync.when(
    data: (customer) {
      if (customer == null) return Stream.value([]);

      return FirebaseFirestore.instance
          .collection('orders')
          .where('customerId', isEqualTo: customer.id)
          .where('isDeleted', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs
            .map((doc) => OrderModel.fromFirestore(doc))
            .toList();
      });
    },
    loading: () => Stream.value([]),
    error: (_, __) => Stream.value([]),
  );
});

class OrderHistoryPageNew extends ConsumerStatefulWidget {
  const OrderHistoryPageNew({super.key});

  @override
  ConsumerState<OrderHistoryPageNew> createState() =>
      _OrderHistoryPageNewState();
}

class _OrderHistoryPageNewState extends ConsumerState<OrderHistoryPageNew> {
  OrderStatus? _filterStatus;
  String _searchQuery = '';

  /// Widest the order list grows on large monitors.
  static const double _contentMaxWidth = 960;

  bool _isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < 600;

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(customerOrdersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Order History'),
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(
            child: ordersAsync.when(
              data: (orders) {
                final filteredOrders = _filterOrders(orders);

                if (filteredOrders.isEmpty) {
                  return _buildEmptyState();
                }

                return _buildOrdersList(filteredOrders);
              },
              loading: () => const AppLoadingState(),
              error: (error, stack) => Center(child: Text('Error: $error')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final isMobile = _isMobile(context);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16 : 24,
              vertical: isMobile ? 12 : 16,
            ),
            child: AppToolbar(
              searchMaxWidth: 420,
              breakpoint: 560,
              search: AppSearchField(
                onChanged: (value) => setState(() => _searchQuery = value),
                hintText: 'Search orders...',
              ),
              filters: [
                if (_filterStatus != null) _buildFilterChip(),
              ],
              trailing: [
                OutlinedButton.icon(
                  onPressed: _showFilterDialog,
                  icon: const Icon(Icons.filter_list, size: 18),
                  label: const Text('Filter'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip() {
    final tone = AppTone.fromColor(
      Color(int.parse(_filterStatus!.statusColor.replaceFirst('#', '0xFF'))),
    );

    return Chip(
      label: Text(_filterStatus!.displayName),
      deleteIcon: const Icon(Icons.close, size: 16),
      onDeleted: () => setState(() => _filterStatus = null),
      backgroundColor: tone.background,
      deleteIconColor: tone.foreground,
      side: BorderSide(color: tone.foreground.withValues(alpha: 0.3)),
      labelStyle: TextStyle(
        color: tone.foreground,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: Icons.receipt_long_outlined,
      title: _filterStatus != null || _searchQuery.isNotEmpty
          ? 'No orders found'
          : 'No orders yet',
      message: _filterStatus != null || _searchQuery.isNotEmpty
          ? 'Try adjusting your filters'
          : 'Start shopping to place your first order',
    );
  }

  Widget _buildOrdersList(List<OrderModel> orders) {
    final isMobile = _isMobile(context);

    return ListView.builder(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 16 : 24,
      ),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
            child: _buildOrderCard(orders[index], isMobile),
          ),
        );
      },
    );
  }

  Widget _buildMetaItem(IconData icon, String text, {Color? color}) {
    final c = color ?? AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color ?? AppColors.textTertiary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: c),
          ),
        ),
      ],
    );
  }

  Widget _buildItemsPreview(OrderModel order) {
    if (order.items.isEmpty) return const SizedBox.shrink();

    final previewItems = order.items.take(4).toList();
    return Row(
      children: [
        for (final item in previewItems)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _buildThumb(item.imageUrl, 36),
          ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            order.items.map((item) => item.productName).join(', '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildThumb(String? imageUrl, double size) {
    return ClipRRect(
      borderRadius: AppRadius.smAll,
      child: Container(
        width: size,
        height: size,
        color: AppColors.neutralSoft,
        child: Image.network(
          ImageUrlHelper.getSafeImageUrl(imageUrl),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              Icons.image_outlined,
              size: size * 0.5,
              color: AppColors.textMuted,
            );
          },
        ),
      ),
    );
  }

  Widget _buildOrderCard(OrderModel order, bool isMobile) {
    final statusColor =
        Color(int.parse(order.status.statusColor.replaceFirst('#', '0xFF')));
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(
            color: order.isEditable
                ? AppColors.warning.withValues(alpha: 0.45)
                : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showOrderDetails(order),
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                                'Order #${order.id.substring(0, 8)}',
                                style: theme.textTheme.titleMedium,
                              ),
                              if (order.isEditable)
                                const AppStatusBadge(
                                  label: 'Editable',
                                  tone: AppTone.warning,
                                  icon: Icons.edit_outlined,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            DateFormat('dd MMM yyyy, hh:mm a')
                                .format(order.createdAt),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppStatusBadge.fromColor(
                      label: order.status.displayName,
                      color: statusColor,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (order.scheduleName != null)
                      _buildMetaItem(
                        Icons.calendar_today_outlined,
                        order.scheduleName!,
                        color: AppColors.textPrimary,
                      ),
                    if (order.deliveryDate != null)
                      _buildMetaItem(
                        Icons.local_shipping_outlined,
                        'Delivery: ${DateFormat('EEE, dd MMM yyyy').format(order.deliveryDate!)}',
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _buildItemsPreview(order),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _buildMetaItem(
                        Icons.shopping_bag_outlined,
                        '${order.items.length} item${order.items.length > 1 ? 's' : ''}',
                      ),
                    ),
                    Text(
                      '₹${order.grandTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
                if (order.isEditable) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: AppRadius.smAll,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          size: 14,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'You can edit this order until ${DateFormat('dd MMM, hh:mm a').format(order.cutoffDateTime!)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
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
      ),
    );
  }

  List<OrderModel> _filterOrders(List<OrderModel> orders) {
    var filtered = orders;

    if (_filterStatus != null) {
      filtered =
          filtered.where((order) => order.status == _filterStatus).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((order) {
        return order.id.toLowerCase().contains(query) ||
            order.scheduleName?.toLowerCase().contains(query) == true ||
            order.items
                .any((item) => item.productName.toLowerCase().contains(query));
      }).toList();
    }

    return filtered;
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter Orders'),
        contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 16),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('All Orders'),
                  leading: Radio<OrderStatus?>(
                    value: null,
                    groupValue: _filterStatus,
                    onChanged: (value) {
                      setState(() => _filterStatus = value);
                      Navigator.pop(context);
                    },
                  ),
                ),
                ...OrderStatus.values.map((status) {
                  return ListTile(
                    title: Text(status.displayName),
                    leading: Radio<OrderStatus?>(
                      value: status,
                      groupValue: _filterStatus,
                      onChanged: (value) {
                        setState(() => _filterStatus = value);
                        Navigator.pop(context);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showOrderDetails(OrderModel order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      constraints: const BoxConstraints(maxWidth: 760),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order Details',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '#${order.id.substring(0, 8)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (order.isEditable)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _editOrder(order);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildDetailSection('Order Information', [
                      _buildDetailRow(
                        'Order ID',
                        '#${order.id.substring(0, 8)}',
                      ),
                      _buildDetailRow('Status', order.status.displayName),
                      _buildDetailRow(
                        'Placed On',
                        DateFormat('dd MMM yyyy, hh:mm a')
                            .format(order.createdAt),
                      ),
                      if (order.scheduleName != null)
                        _buildDetailRow('Schedule', order.scheduleName!),
                      if (order.deliveryDate != null)
                        _buildDetailRow(
                          'Delivery Date',
                          DateFormat('dd MMM yyyy')
                              .format(order.deliveryDate!),
                        ),
                      if (order.deliveryTimeSlot != null)
                        _buildDetailRow('Time Slot', order.deliveryTimeSlot!),
                    ]),
                    const SizedBox(height: AppSpacing.lg),
                    _buildDetailSection('Items (${order.items.length})', [
                      ...buildFarmerGroupedWidgets(
                        order.items,
                        farmerIdOf: (item) => item.farmerId,
                        farmerNameOf: (item) => item.farmerName,
                        itemBuilder: (item, _) => _buildOrderItem(item),
                      ),
                    ]),
                    const SizedBox(height: AppSpacing.lg),
                    _buildDetailSection('Payment', [
                      _buildDetailRow(
                        'Payment Method',
                        order.paymentMethod?.toUpperCase() ?? 'N/A',
                      ),
                      _buildDetailRow(
                        'Payment Status',
                        order.paymentStatus?.toUpperCase() ?? 'N/A',
                      ),
                      _buildDetailRow(
                        'Total Amount',
                        '₹${order.grandTotal.toStringAsFixed(2)}',
                        isBold: true,
                      ),
                    ]),
                    if (order.deliveryInstructions != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      _buildDetailSection('Delivery Instructions', [
                        Text(
                          order.deliveryInstructions!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ]),
                    ],
                    // Footer with View Bill button (show for all orders except cancelled)
                    if (order.status != OrderStatus.cancelled) ...[
                      const SizedBox(height: AppSpacing.xl),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _viewBill(order),
                          icon: const Icon(
                            Icons.receipt_long_outlined,
                            size: 20,
                          ),
                          label: const Text('View Bill'),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _viewBill(OrderModel order) async {
    try {
      // A draft bill is re-derived from the persisted order first, so the
      // invoice always reflects the latest edits. Final bills are untouched.
      final bill = await BillService().syncDraftBillWithOrder(
        orderId: order.id,
        updatedBy: order.customerId,
      );

      if (bill == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bill not yet generated for this order'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (mounted) {
        Navigator.pop(context); // Close order details
        showDialog(
          context: context,
          builder: (context) => BillViewDialog(bill: bill),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading bill: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildDetailSection(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: isBold ? 16 : 14,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
                color: isBold ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItem(OrderItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _buildThumb(item.imageUrl, 48),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.formattedQuantity} × ₹${item.price.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '₹${item.totalPrice.toStringAsFixed(2)}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  void _editOrder(OrderModel order) {
    // TODO: Implement order editing
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order editing feature coming soon!'),
        backgroundColor: Color(0xFF4CAF50),
      ),
    );
  }
}
