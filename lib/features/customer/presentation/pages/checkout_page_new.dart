import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/farmer_group_header.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/providers/schedule_cart_provider.dart';
import 'package:f2c/features/customer/providers/customer_providers.dart';
import 'package:f2c/features/customer/services/bill_service.dart';
import 'package:f2c/features/customer/models/schedule_cart_model.dart';
import 'package:f2c/features/customer/models/cart_item_model.dart';
import 'package:intl/intl.dart';

class CheckoutPageNew extends ConsumerStatefulWidget {
  const CheckoutPageNew({super.key});

  @override
  ConsumerState<CheckoutPageNew> createState() => _CheckoutPageNewState();
}

class _CheckoutPageNewState extends ConsumerState<CheckoutPageNew> {
  final _formKey = GlobalKey<FormState>();
  final _deliveryInstructionsController = TextEditingController();
  String _paymentMethod = 'cash_on_delivery';
  bool _isProcessing = false;
  Map<String, List<OrderModel>> _existingOrders = {};
  bool _isLoadingOrders = false;

  @override
  void initState() {
    super.initState();
    _loadExistingOrders();
  }

  Future<void> _loadExistingOrders() async {
    final customerAsync = ref.read(currentCustomerProvider);
    final customer = customerAsync.value;
    if (customer == null) return;

    setState(() => _isLoadingOrders = true);

    try {
      final carts = ref.read(scheduleCartsProvider);
      final existingOrdersMap = <String, List<OrderModel>>{};

      for (final cart in carts.values) {
        final ordersSnapshot = await FirebaseFirestore.instance
            .collection('orders')
            .where('customerId', isEqualTo: customer.id)
            .where('scheduleId', isEqualTo: cart.scheduleId)
            .where('status', isEqualTo: 'pending')
            .where('isDeleted', isEqualTo: false)
            .get();

        final orders = ordersSnapshot.docs
            .map((doc) => OrderModel.fromFirestore(doc))
            .where((order) {
              if (order.deliveryDate == null) return false;
              final orderDate = DateTime(
                order.deliveryDate!.year,
                order.deliveryDate!.month,
                order.deliveryDate!.day,
              );
              final cartDate = DateTime(
                cart.deliveryDate.year,
                cart.deliveryDate.month,
                cart.deliveryDate.day,
              );
              return orderDate.isAtSameMomentAs(cartDate) && order.isEditable;
            })
            .toList();

        if (orders.isNotEmpty) {
          existingOrdersMap[cart.scheduleId] = orders;
        }
      }

      setState(() => _existingOrders = existingOrdersMap);
    } catch (e) {
      print('Error loading existing orders: $e');
    } finally {
      setState(() => _isLoadingOrders = false);
    }
  }

  @override
  void dispose() {
    _deliveryInstructionsController.dispose();
    super.dispose();
  }

  bool _isMobile(BuildContext context) => MediaQuery.of(context).size.width < 600;

  /// Content width at which the summary moves into a sticky right column.
  static const double _twoColumnMinWidth = 1024;
  static const double _contentMaxWidth = 1240;
  static const double _sidebarWidth = 380;

  @override
  Widget build(BuildContext context) {
    final carts = ref.watch(scheduleCartsProvider);
    final customerAsync = ref.watch(currentCustomerProvider);
    final modifiableCarts = carts.values.where((cart) => cart.canModify).toList()
      ..sort((a, b) => a.cutoffDateTime.compareTo(b.cutoffDateTime));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Checkout'),
      ),
      body: customerAsync.when(
        data: (customer) {
          if (customer == null) {
            return const Center(child: Text('Customer not found'));
          }

          if (modifiableCarts.isEmpty) {
            return _buildEmptyCheckout();
          }

          if (_isLoadingOrders) {
            return const AppLoadingState();
          }

          return _buildCheckoutContent(context, customer, modifiableCarts);
        },
        loading: () => const AppLoadingState(),
        error: (error, stack) => Center(child: Text('Error: $error')),
      ),
    );
  }

  Widget _buildEmptyCheckout() {
    return AppEmptyState(
      icon: Icons.shopping_cart_outlined,
      title: 'No items to checkout',
      message: 'All items are past their cutoff time',
      action: ElevatedButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back to Shopping'),
      ),
    );
  }

  Widget _buildCheckoutContent(
    BuildContext context,
    dynamic customer,
    List<ScheduleCartModel> carts,
  ) {
    final isMobile = _isMobile(context);

    return Form(
      key: _formKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= _twoColumnMinWidth) {
            return _buildDesktopLayout(customer, carts);
          }

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: _buildMobileLayout(customer, carts),
                    ),
                  ),
                ),
              ),
              _buildCheckoutFooter(carts),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMobileLayout(dynamic customer, List<ScheduleCartModel> carts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCustomerInfo(customer),
        const SizedBox(height: AppSpacing.lg),
        _buildOrderSummary(carts),
        const SizedBox(height: AppSpacing.lg),
        _buildDeliveryInstructions(),
        const SizedBox(height: AppSpacing.lg),
        _buildPaymentMethod(),
      ],
    );
  }

  Widget _buildDesktopLayout(dynamic customer, List<ScheduleCartModel> carts) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 24, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildCustomerInfo(customer),
                    const SizedBox(height: AppSpacing.xl),
                    _buildOrderSummary(carts),
                    const SizedBox(height: AppSpacing.xl),
                    _buildDeliveryInstructions(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildPaymentMethod(),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: _sidebarWidth + 32,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(0, 24, 32, 32),
                child: _buildSidebarSummary(carts),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerInfo(dynamic customer) {
    return AppSectionCard(
      title: 'Customer Information',
      icon: Icons.person_outline,
      child: AppFormGrid(
        minColumnWidth: 220,
        runSpacing: AppSpacing.md,
        children: [
          _buildInfoRow(Icons.person_outline, 'Name', customer.name),
          _buildInfoRow(Icons.email_outlined, 'Email', customer.email),
          _buildInfoRow(Icons.phone_outlined, 'Phone', customer.phone),
          if (customer.alternativePhone != null)
            _buildInfoRow(Icons.phone_outlined, 'Alt Phone', customer.alternativePhone!),
          _buildInfoRow(Icons.apartment_outlined, 'Apartment', customer.apartmentName),
          AppFormGridItem(
            fullWidth: true,
            child: _buildInfoRow(Icons.location_on_outlined, 'Address', customer.address),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.textTertiary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrderSummary(List<ScheduleCartModel> carts) {
    return AppSectionCard(
      title: 'Order Items',
      subtitle: 'Each schedule will be processed as a separate order',
      icon: Icons.shopping_basket_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < carts.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.lg),
            _buildScheduleCartSummary(carts[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaLine(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.textTertiary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleCartSummary(ScheduleCartModel cart) {
    final existingOrders = _existingOrders[cart.scheduleId];
    final hasExistingOrder = existingOrders != null && existingOrders.isNotEmpty;
    final existingOrder = hasExistingOrder ? existingOrders.first : null;
    final tone = hasExistingOrder ? AppTone.warning : AppTone.primary;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: hasExistingOrder
              ? AppColors.warning.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.all(
              _isMobile(context) ? AppSpacing.md : AppSpacing.lg,
            ),
            color: AppColors.surfaceMuted,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: tone.background,
                        borderRadius: AppRadius.mdAll,
                      ),
                      child: Icon(
                        hasExistingOrder ? Icons.merge : Icons.calendar_today_outlined,
                        size: 18,
                        color: tone.foreground,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cart.scheduleName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          AppStatusBadge(
                            label: hasExistingOrder ? 'Merging with existing order' : 'New Order',
                            tone: hasExistingOrder ? AppTone.warning : AppTone.success,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _buildMetaLine(
                      Icons.local_shipping_outlined,
                      'Delivery: ${DateFormat('EEE, dd MMM yyyy').format(cart.deliveryDate)}',
                    ),
                    _buildMetaLine(
                      Icons.access_time,
                      'Time: ${cart.deliveryTime}',
                    ),
                    _buildMetaLine(
                      Icons.edit_calendar_outlined,
                      'Editable until: ${DateFormat('dd MMM, hh:mm a').format(cart.cutoffDateTime)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: EdgeInsets.all(
              _isMobile(context) ? AppSpacing.md : AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Show existing order items if merging
                if (hasExistingOrder && existingOrder != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft.withValues(alpha: 0.5),
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.history, size: 16, color: AppColors.warning),
                            SizedBox(width: 8),
                            Text(
                              'Existing Order Items',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ...buildFarmerGroupedWidgets(
                          existingOrder.items,
                          farmerIdOf: (item) => item.farmerId,
                          farmerNameOf: (item) => item.farmerName,
                          itemBuilder: (item, _) =>
                              _buildExistingItemRow(item, cart),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // New cart items
                Row(
                  children: [
                    const Icon(
                      Icons.add_shopping_cart,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      hasExistingOrder ? 'New Items to Add' : 'Cart Items',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ...buildFarmerGroupedWidgets(
                  cart.items.values,
                  farmerIdOf: (item) => item.farmerId,
                  farmerNameOf: (item) => item.farmerName,
                  itemBuilder: (item, _) => _buildCartItemRow(item, cart),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Order Total',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (hasExistingOrder && existingOrder != null)
                            Text(
                              'Existing: ₹${existingOrder.totalAmount.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${cart.totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (hasExistingOrder && existingOrder != null)
                          Text(
                            'Merged: ₹${(existingOrder.totalAmount + cart.totalAmount).toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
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

  Widget _buildStepperButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color? color,
  }) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 18),
      color: color ?? AppColors.textSecondary,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      style: const ButtonStyle(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildCartItemRow(CartItemModel item, ScheduleCartModel cart) {
    final isMobile = _isMobile(context);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.productName,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 2,
        ),
        const SizedBox(height: 2),
        Text(
          '${item.formattedQuantity} × ₹${item.price.toStringAsFixed(2)}',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );

    final stepper = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.borderStrong),
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildStepperButton(
            icon: Icons.remove,
            tooltip: 'Decrease',
            onPressed: () {
              ref.read(scheduleCartsProvider.notifier).decrementQuantity(cart.scheduleId, item.productId);
            },
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32),
            child: Text(
              item.formattedQuantity,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          _buildStepperButton(
            icon: Icons.add,
            tooltip: 'Increase',
            color: AppColors.primary,
            onPressed: () {
              ref.read(scheduleCartsProvider.notifier).incrementQuantity(cart.scheduleId, item.productId);
            },
          ),
        ],
      ),
    );

    final deleteButton = IconButton(
      tooltip: 'Remove',
      icon: const Icon(Icons.delete_outline, size: 20),
      color: AppColors.textTertiary,
      onPressed: () {
        ref.read(scheduleCartsProvider.notifier).removeItem(cart.scheduleId, item.productId);
      },
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );

    final total = Text(
      '₹${item.totalPrice.toStringAsFixed(2)}',
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: total,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: stepper,
                      ),
                    ),
                    const Spacer(),
                    deleteButton,
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: info),
                const SizedBox(width: AppSpacing.md),
                stepper,
                const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: 88,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: total,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                deleteButton,
              ],
            ),
    );
  }

  Widget _buildExistingItemRow(OrderItem item, ScheduleCartModel cart) {
    final isMobile = _isMobile(context);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.productName,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 2,
        ),
        const SizedBox(height: 2),
        Text(
          '${item.formattedQuantity} × ₹${item.price.toStringAsFixed(2)}',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );

    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline, size: 20),
          color: AppColors.warning,
          onPressed: () {
            _showRemoveExistingItemDialog(item, cart);
          },
          tooltip: 'Remove from existing order',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
        const SizedBox(width: 4),
        AppStatusBadge(
          label: item.formattedQuantity,
          tone: AppTone.warning,
          dot: false,
        ),
      ],
    );

    final total = Text(
      '₹${item.totalPrice.toStringAsFixed(2)}',
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: AppSpacing.sm),
                    total,
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(alignment: Alignment.centerLeft, child: controls),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: info),
                const SizedBox(width: AppSpacing.sm),
                controls,
                const SizedBox(width: AppSpacing.md),
                total,
              ],
            ),
    );
  }

  Future<void> _showRemoveExistingItemDialog(OrderItem item, ScheduleCartModel cart) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Item from Existing Order'),
        content: Text('Are you sure you want to remove ${item.productName} from your existing order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Remove item from existing order
      try {
        final existingOrders = _existingOrders[cart.scheduleId];
        if (existingOrders != null && existingOrders.isNotEmpty) {
          final existingOrder = existingOrders.first;
          final orderRef = FirebaseFirestore.instance.collection('orders').doc(existingOrder.id);

          // Remove from the order as currently persisted, not our local copy.
          await FirebaseFirestore.instance.runTransaction((transaction) async {
            final snapshot = await transaction.get(orderRef);
            if (!snapshot.exists) {
              throw Exception('Order no longer exists');
            }
            final currentOrder = OrderModel.fromFirestore(snapshot);
            if (!currentOrder.isEditable) {
              throw Exception('This order can no longer be edited');
            }

            final updatedOrder = currentOrder.copyWith(
              items: currentOrder.items
                  .where((i) => i.productId != item.productId)
                  .toList(),
            );

            transaction.update(orderRef, {
              'items': updatedOrder.items.map((i) => i.toJson()).toList(),
              'totalAmount': updatedOrder.subtotal,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          });

          // Bring the draft bill in line with the order we just saved.
          await BillService().syncDraftBillWithOrder(
            orderId: existingOrder.id,
            updatedBy: existingOrder.customerId,
          );

          // Reload orders
          await _loadExistingOrders();
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Item removed from existing order'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error removing item: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }


  Widget _buildDeliveryInstructions() {
    return AppSectionCard(
      title: 'Delivery Instructions',
      icon: Icons.note_alt_outlined,
      child: TextFormField(
        controller: _deliveryInstructionsController,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Add any special instructions for delivery (optional)',
        ),
      ),
    );
  }

  Widget _buildPaymentMethod() {
    return AppSectionCard(
      title: 'Payment Method',
      icon: Icons.payment_outlined,
      child: AppFormGrid(
        minColumnWidth: 260,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          _buildPaymentOption(
            'cash_on_delivery',
            'Cash on Delivery',
            Icons.payments_outlined,
            'Pay when you receive your order',
          ),
          _buildPaymentOption(
            'online',
            'Online Payment',
            Icons.credit_card,
            'Pay now using UPI, Card, or Net Banking',
            isComingSoon: true,
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOption(
    String value,
    String title,
    IconData icon,
    String subtitle, {
    bool isComingSoon = false,
  }) {
    final isSelected = _paymentMethod == value;

    return Material(
      color: isSelected
          ? AppColors.primarySubtle
          : isComingSoon
              ? AppColors.surfaceMuted
              : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isComingSoon ? null : () => setState(() => _paymentMethod = value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 12, 12),
          child: Row(
            children: [
              Radio<String>(
                value: value,
                groupValue: _paymentMethod,
                onChanged: isComingSoon ? null : (val) => setState(() => _paymentMethod = val!),
                activeColor: AppColors.primary,
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isComingSoon
                      ? AppColors.neutralSoft
                      : isSelected
                          ? AppColors.primarySoft
                          : AppColors.neutralSoft,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(
                  icon,
                  color: isComingSoon
                      ? AppColors.textMuted
                      : isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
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
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isComingSoon
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (isComingSoon)
                          const AppStatusBadge(
                            label: 'Coming Soon',
                            tone: AppTone.warning,
                            dot: false,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textTertiary,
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
  }

  /// "N separate order(s) will be created" note shown next to Place Orders.
  Widget _buildOrdersNote(List<ScheduleCartModel> carts) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.infoSoft.withValues(alpha: 0.6),
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.info),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '${carts.length} separate order${carts.length > 1 ? 's' : ''} will be created',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceOrderButton(List<ScheduleCartModel> carts) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isProcessing ? null : () => _placeOrder(carts),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
        ),
        child: _isProcessing
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Place Orders',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${carts.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Desktop: sticky summary column with the Place Orders action.
  Widget _buildSidebarSummary(List<ScheduleCartModel> carts) {
    final cartTotal = carts.fold<double>(
      0,
      (total, cart) => total + cart.totalAmount,
    );

    return AppSectionCard(
      title: 'Order Summary',
      icon: Icons.receipt_long_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final cart in carts) ...[
            Builder(
              builder: (context) {
                final existingOrders = _existingOrders[cart.scheduleId];
                final hasExistingOrder =
                    existingOrders != null && existingOrders.isNotEmpty;
                final existingOrder =
                    hasExistingOrder ? existingOrders.first : null;

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cart.scheduleName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hasExistingOrder
                                  ? 'Merging with existing order'
                                  : 'New Order',
                              style: TextStyle(
                                fontSize: 12,
                                color: hasExistingOrder
                                    ? AppColors.warning
                                    : AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₹${cart.totalAmount.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (hasExistingOrder && existingOrder != null)
                            Text(
                              'Merged: ₹${(existingOrder.totalAmount + cart.totalAmount).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const Divider(),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Cart Total',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                '₹${cartTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildOrdersNote(carts),
          const SizedBox(height: AppSpacing.md),
          _buildPlaceOrderButton(carts),
        ],
      ),
    );
  }

  /// Phone / tablet: Place Orders pinned to the bottom of the screen.
  Widget _buildCheckoutFooter(List<ScheduleCartModel> carts) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppShadows.md,
      ),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildOrdersNote(carts),
                  const SizedBox(height: AppSpacing.md),
                  _buildPlaceOrderButton(carts),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _placeOrder(List<ScheduleCartModel> carts) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isProcessing = true);

    try {
      final customerAsync = ref.read(currentCustomerProvider);
      final customer = customerAsync.value;

      if (customer == null) {
        throw Exception('Customer not found');
      }

      final firestore = FirebaseFirestore.instance;
      final now = DateTime.now();
      final plans = <_CartOrderPlan>[];

      // Check for existing pending orders for each schedule
      for (final cart in carts) {
        // Fetch schedule to get charges
        final scheduleDoc = await FirebaseFirestore.instance
            .collection('operational_schedules')
            .doc(cart.scheduleId)
            .get();
        
        double deliveryCharges = 0.0;
        double cleaningCharges = 0.0;
        
        if (scheduleDoc.exists) {
          final scheduleData = scheduleDoc.data();
          deliveryCharges = (scheduleData?['deliveryCharges'] as num?)?.toDouble() ?? 0.0;
          cleaningCharges = (scheduleData?['cleaningCharges'] as num?)?.toDouble() ?? 0.0;
        }
        
        // Query for existing pending order with same schedule and delivery date
        final existingOrdersSnapshot = await FirebaseFirestore.instance
            .collection('orders')
            .where('customerId', isEqualTo: customer.id)
            .where('scheduleId', isEqualTo: cart.scheduleId)
            .where('status', isEqualTo: 'pending')
            .where('isDeleted', isEqualTo: false)
            .get();

        // Filter by delivery date (Firestore doesn't support multiple where clauses on different fields easily)
        final existingOrders = existingOrdersSnapshot.docs
            .map((doc) => OrderModel.fromFirestore(doc))
            .where((order) {
              if (order.deliveryDate == null) return false;
              final orderDate = DateTime(
                order.deliveryDate!.year,
                order.deliveryDate!.month,
                order.deliveryDate!.day,
              );
              final cartDate = DateTime(
                cart.deliveryDate.year,
                cart.deliveryDate.month,
                cart.deliveryDate.day,
              );
              return orderDate.isAtSameMomentAs(cartDate) && 
                     order.isEditable; // Only merge if still editable
            })
            .toList();

        plans.add(
          _CartOrderPlan(
            cart: cart,
            orderRef: existingOrders.isNotEmpty
                ? firestore.collection('orders').doc(existingOrders.first.id)
                : firestore.collection('orders').doc(),
            mergeIntoExisting: existingOrders.isNotEmpty,
            deliveryCharges: deliveryCharges,
            cleaningCharges: cleaningCharges,
          ),
        );
      }

      // Merge into existing orders inside a transaction so the merge is
      // applied to the order as it is persisted right now (not the copy we
      // queried above), and concurrent edits can't be overwritten.
      await firestore.runTransaction((transaction) async {
        final existingSnapshots = <String, DocumentSnapshot>{};
        for (final plan in plans.where((p) => p.mergeIntoExisting)) {
          existingSnapshots[plan.orderRef.id] =
              await transaction.get(plan.orderRef);
        }

        for (final plan in plans) {
          final cart = plan.cart;
          final orderRef = plan.orderRef;

          if (plan.mergeIntoExisting) {
            final snapshot = existingSnapshots[orderRef.id]!;
            if (!snapshot.exists) {
              throw Exception(
                'Your existing order for ${cart.scheduleName} no longer exists. Please try again.',
              );
            }
            final existingOrder = OrderModel.fromFirestore(snapshot);
            if (!existingOrder.isEditable) {
              throw Exception(
                'Your existing order for ${cart.scheduleName} can no longer be edited.',
              );
            }

            // Merge items - combine quantities if same product, add new items
            final Map<String, OrderItem> mergedItems = {};

            // Add existing items
            for (final item in existingOrder.items) {
              mergedItems[item.productId] = item;
            }

            // Add/merge new items
            for (final cartItem in cart.items.values) {
              if (mergedItems.containsKey(cartItem.productId)) {
                // Same product - add quantities
                final existingItem = mergedItems[cartItem.productId]!;
                mergedItems[cartItem.productId] = existingItem.copyWith(
                  quantity: existingItem.quantity + cartItem.quantity,
                );
              } else {
                // New product - add to order
                mergedItems[cartItem.productId] = OrderItem(
                  productId: cartItem.productId,
                  productName: cartItem.productName,
                  productCategory: cartItem.productCategory,
                  price: cartItem.price,
                  unit: cartItem.unit,
                  imageUrl: cartItem.imageUrl,
                  quantity: cartItem.quantity,
                  farmerId: cartItem.farmerId,
                  farmerName: cartItem.farmerName,
                );
              }
            }

            // Update existing order (keep existing charges, don't override)
            final mergedOrder = existingOrder.copyWith(
              items: mergedItems.values.toList(),
              deliveryInstructions: _deliveryInstructionsController.text.trim().isEmpty
                  ? existingOrder.deliveryInstructions
                  : _deliveryInstructionsController.text.trim(),
            );
            final updatedOrder =
                mergedOrder.copyWith(totalAmount: mergedOrder.subtotal);

            transaction.update(
              orderRef,
              updatedOrder.toFirestore()
                ..['updatedAt'] = FieldValue.serverTimestamp(),
            );
          } else {
            // Create new order
            final order = OrderModel(
              id: orderRef.id,
              customerId: customer.id,
              customerName: customer.name,
              customerEmail: customer.email,
              apartmentId: customer.apartmentId,
              apartmentName: customer.apartmentName,
              scheduleId: cart.scheduleId,
              scheduleName: cart.scheduleName,
              deliveryDate: cart.deliveryDate,
              deliveryTimeSlot: cart.deliveryTime,
              cutoffDateTime: cart.cutoffDateTime,
              hubName: cart.hubName,
              items: cart.items.values
                  .map((item) => OrderItem(
                        productId: item.productId,
                        productName: item.productName,
                        productCategory: item.productCategory,
                        price: item.price,
                        unit: item.unit,
                        imageUrl: item.imageUrl,
                        quantity: item.quantity,
                        farmerId: item.farmerId,
                        farmerName: item.farmerName,
                      ))
                  .toList(),
              totalAmount: cart.totalAmount,
              status: OrderStatus.pending,
              createdAt: now,
              scheduledDate: cart.deliveryDate,
              deliveryInstructions: _deliveryInstructionsController.text.trim().isEmpty
                  ? null
                  : _deliveryInstructionsController.text.trim(),
              paymentMethod: _paymentMethod,
              paymentStatus: _paymentMethod == 'cash_on_delivery' ? 'pending' : 'paid',
              canEdit: true,
              // Add charges from schedule
              deliveryCharges: plan.deliveryCharges,
              cleaningCharges: plan.cleaningCharges,
            );

            transaction.set(orderRef, order.toFirestore());

            // The bill is written in the same transaction, so an order can
            // never be saved without its bill.
            final billRef = firestore
                .collection('bills')
                .doc(BillService.billDocIdForOrder(orderRef.id));
            transaction.set(
              billRef,
              BillService.buildDraftBill(
                order: order,
                customerName: customer.name,
                customerPhone: customer.phone,
                customerEmail: customer.email,
                customerAddress: '${customer.apartmentName}',
                scheduleName: cart.scheduleName,
                generatedBy: customer.id,
                billId: billRef.id,
                now: now,
              ).toFirestore(),
            );
          }
        }
      });

      // Generate a bill for new orders, and bring the draft bill of merged
      // orders up to date with the order that was just committed.
      final billService = BillService();
      final userId = customer.id; // Use customer ID as generated by

      for (final plan in plans) {
        final existingBill = await billService.syncDraftBillWithOrder(
          orderId: plan.orderRef.id,
          updatedBy: userId,
        );
        if (existingBill != null) continue;

        final orderDoc = await plan.orderRef.get();
        if (!orderDoc.exists) continue;

        await billService.generateBillFromOrder(
          order: OrderModel.fromFirestore(orderDoc),
          customerName: customer.name,
          customerPhone: customer.phone,
          customerEmail: customer.email,
          customerAddress: '${customer.apartmentName}',
          scheduleName: plan.cart.scheduleName,
          generatedBy: userId,
        );
      }

      // Clear the carts
      ref.read(scheduleCartsProvider.notifier).clearAll();

      if (!mounted) return;

      // Show success dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: Color(0xFF4CAF50),
                  size: 32,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Order Placed Successfully!',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your items have been added to your order${carts.length > 1 ? 's' : ''}:',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              ...carts.map((cart) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(Icons.check, size: 16, color: Color(0xFF4CAF50)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${cart.scheduleName} - ₹${cart.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              )),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Items added to existing orders will be combined. You can edit until cutoff time.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue[900],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to dashboard
              },
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Continue Shopping'),
            ),
          ],
        ),
      );
    } catch (e, stackTrace) {
      if (!mounted) return;

      print('Error placing order: $e');
      print('Stack trace: $stackTrace');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error placing order: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Details',
            textColor: Colors.white,
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Error Details'),
                  content: SingleChildScrollView(
                    child: Text(e.toString()),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}

/// Where a schedule cart's items will be written during checkout: merged into
/// an existing editable order, or into a newly created one.
class _CartOrderPlan {
  final ScheduleCartModel cart;
  final DocumentReference<Map<String, dynamic>> orderRef;
  final bool mergeIntoExisting;
  final double deliveryCharges;
  final double cleaningCharges;

  const _CartOrderPlan({
    required this.cart,
    required this.orderRef,
    required this.mergeIntoExisting,
    required this.deliveryCharges,
    required this.cleaningCharges,
  });
}
