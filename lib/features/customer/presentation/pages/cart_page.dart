import 'package:flutter/material.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/farmer_group_header.dart';
import 'package:f2c/core/utils/image_url_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:f2c/features/customer/providers/schedule_cart_provider.dart';
import 'package:f2c/features/customer/models/schedule_cart_model.dart';
import 'package:f2c/features/customer/models/cart_item_model.dart';
import 'package:f2c/features/customer/presentation/pages/checkout_page_new.dart';

class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  /// Content width at which the order summary moves into a right column.
  static const double _twoColumnMinWidth = 960;
  static const double _contentMaxWidth = 1240;
  static const double _summaryWidth = 360;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carts = ref.watch(scheduleCartsProvider);
    final sortedCarts = carts.values.toList()
      ..sort((a, b) => a.cutoffDateTime.compareTo(b.cutoffDateTime));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Cart'),
      ),
      body: sortedCarts.isEmpty
          ? _buildEmptyCart(context)
          : LayoutBuilder(
              builder: (context, constraints) {
                final twoColumn = constraints.maxWidth >= _twoColumnMinWidth;
                final isPhone = constraints.maxWidth < 600;
                final padding = isPhone ? 16.0 : 24.0;

                final itemsList = ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    padding,
                    padding,
                    twoColumn ? 0 : padding,
                    padding,
                  ),
                  itemCount: sortedCarts.length,
                  itemBuilder: (context, index) {
                    return _buildScheduleCartAccordion(
                      context,
                      ref,
                      sortedCarts[index],
                      isPhone,
                    );
                  },
                );

                if (!twoColumn) {
                  return Column(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: itemsList,
                          ),
                        ),
                      ),
                      _buildCheckoutSummary(context, ref, sortedCarts),
                    ],
                  );
                }

                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: _contentMaxWidth),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: itemsList),
                        SizedBox(
                          width: _summaryWidth + padding * 2,
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(padding),
                            child: _buildSummaryCard(
                              context,
                              ref,
                              sortedCarts,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyCart(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.shopping_cart_outlined,
      title: 'Your cart is empty',
      message: 'Add products from schedules to get started',
    );
  }

  Widget _buildScheduleCartAccordion(
    BuildContext context,
    WidgetRef ref,
    ScheduleCartModel cart,
    bool isPhone,
  ) {
    final isPastCutoff = cart.isPastCutoff;
    final canModify = cart.canModify;
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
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
            horizontal: isPhone ? 12 : 16,
            vertical: 8,
          ),
          childrenPadding: EdgeInsets.fromLTRB(
            isPhone ? 12 : 16,
            0,
            isPhone ? 12 : 16,
            isPhone ? 12 : 16,
          ),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isPastCutoff ? AppColors.errorSoft : AppColors.primarySoft,
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(
              isPastCutoff ? Icons.lock_clock : Icons.calendar_today_outlined,
              color: isPastCutoff ? AppColors.error : AppColors.primary,
              size: 20,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cart.scheduleName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      cart.hubName,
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
          subtitle: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildInfoRow(
                  Icons.local_shipping_outlined,
                  'Delivery: ${DateFormat('EEE, dd MMM').format(cart.deliveryDate)}',
                  AppColors.textSecondary,
                ),
                _buildInfoRow(
                  Icons.access_time,
                  cart.deliveryTime,
                  AppColors.textSecondary,
                ),
                _buildInfoRow(
                  isPastCutoff ? Icons.lock : Icons.shopping_bag_outlined,
                  isPastCutoff
                      ? 'Cutoff passed - Cannot modify'
                      : 'Order by: ${DateFormat('EEE, dd MMM HH:mm').format(cart.cutoffDateTime)}',
                  isPastCutoff ? AppColors.error : AppColors.textSecondary,
                ),
                if (!isPastCutoff)
                  AppStatusBadge(
                    label: cart.formattedTimeRemaining,
                    tone: AppTone.warning,
                    icon: Icons.timer_outlined,
                  ),
              ],
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹${cart.totalAmount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: isPhone ? 15 : 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '${cart.itemCount} item${cart.itemCount > 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          children: [
            const Divider(),
            const SizedBox(height: AppSpacing.md),
            ...buildFarmerGroupedWidgets(
              cart.items.values,
              farmerIdOf: (item) => item.farmerId,
              farmerNameOf: (item) => item.farmerName,
              itemBuilder: (item, _) => _buildCartItem(
                context,
                ref,
                cart.scheduleId,
                item,
                canModify,
                isPhone,
              ),
            ),
            if (canModify) ...[
              const Divider(),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    _showClearCartDialog(context, ref, cart.scheduleId);
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Clear Cart'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuantityStepper(
    WidgetRef ref,
    String scheduleId,
    CartItemModel item,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.borderStrong),
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Decrease',
            icon: const Icon(Icons.remove, size: 18),
            onPressed: () {
              ref
                  .read(scheduleCartsProvider.notifier)
                  .decrementQuantity(scheduleId, item.productId);
            },
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(
              minWidth: 36,
              minHeight: 36,
            ),
            style: const ButtonStyle(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 36),
            child: Text(
              item.formattedQuantity,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Increase',
            icon: const Icon(Icons.add, size: 18, color: AppColors.primary),
            onPressed: () {
              ref
                  .read(scheduleCartsProvider.notifier)
                  .incrementQuantity(scheduleId, item.productId);
            },
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(
              minWidth: 36,
              minHeight: 36,
            ),
            style: const ButtonStyle(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItem(
    BuildContext context,
    WidgetRef ref,
    String scheduleId,
    CartItemModel item,
    bool canModify,
    bool isPhone,
  ) {
    final imageSize = isPhone ? 56.0 : 64.0;

    final image = ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: Image.network(
        ImageUrlHelper.getSafeImageUrl(item.imageUrl),
        width: imageSize,
        height: imageSize,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: imageSize,
            height: imageSize,
            color: AppColors.neutralSoft,
            child: const Icon(Icons.image_outlined, color: AppColors.textMuted),
          );
        },
      ),
    );

    final details = Column(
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
          '₹${item.price.toStringAsFixed(2)} / ${item.unit}',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textTertiary,
          ),
        ),
        if (item.farmerName != null) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(
                Icons.agriculture,
                size: 12,
                color: AppColors.primary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.farmerName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final quantity = canModify
        ? _buildQuantityStepper(ref, scheduleId, item)
        : Text(
            item.formattedQuantity,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          );

    final lineTotal = Text(
      '₹${item.totalPrice.toStringAsFixed(2)}',
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 15,
        color: AppColors.textPrimary,
      ),
    );

    final removeButton = IconButton(
      tooltip: 'Remove',
      onPressed: () {
        ref
            .read(scheduleCartsProvider.notifier)
            .removeItem(scheduleId, item.productId);
      },
      icon: const Icon(Icons.delete_outline, size: 20),
      color: AppColors.error,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: isPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    image,
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: details),
                    if (canModify) ...[
                      const SizedBox(width: AppSpacing.xs),
                      removeButton,
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    quantity,
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: lineTotal,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                image,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: details),
                const SizedBox(width: AppSpacing.md),
                quantity,
                const SizedBox(width: AppSpacing.lg),
                SizedBox(
                  width: 96,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: lineTotal,
                  ),
                ),
                if (canModify) ...[
                  const SizedBox(width: AppSpacing.xs),
                  removeButton,
                ],
              ],
            ),
    );
  }

  /// Desktop: the order summary card in the right column.
  Widget _buildSummaryCard(
    BuildContext context,
    WidgetRef ref,
    List<ScheduleCartModel> carts,
  ) {
    final totalAmount = ref.watch(cartTotalProvider);
    final modifiableCarts = carts.where((cart) => cart.canModify).toList();
    final theme = Theme.of(context);

    return AppSectionCard(
      title: 'Order Summary',
      icon: Icons.receipt_long_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final cart in carts)
            Padding(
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
                          cart.isPastCutoff
                              ? 'Cutoff passed - Cannot modify'
                              : '${cart.itemCount} item${cart.itemCount > 1 ? 's' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: cart.isPastCutoff
                                ? AppColors.error
                                : AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    '₹${cart.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Amount',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                '₹${totalAmount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildCheckoutButton(context, ref, modifiableCarts),
        ],
      ),
    );
  }

  Widget _buildCheckoutButton(
    BuildContext context,
    WidgetRef ref,
    List<ScheduleCartModel> modifiableCarts,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: modifiableCarts.isEmpty
            ? null
            : () {
                _proceedToCheckout(context, ref, modifiableCarts);
              },
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
        ),
        child: Text(
          modifiableCarts.isEmpty
              ? 'All Orders Past Cutoff'
              : 'Proceed to Checkout (${modifiableCarts.length} schedule${modifiableCarts.length > 1 ? 's' : ''})',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  /// Phone / tablet: the summary pinned to the bottom of the screen.
  Widget _buildCheckoutSummary(
    BuildContext context,
    WidgetRef ref,
    List<ScheduleCartModel> carts,
  ) {
    final totalAmount = ref.watch(cartTotalProvider);
    final modifiableCarts = carts.where((cart) => cart.canModify).toList();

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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Total Amount',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        '₹${totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _buildCheckoutButton(context, ref, modifiableCarts),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showClearCartDialog(
    BuildContext context,
    WidgetRef ref,
    String scheduleId,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Cart'),
        content: const Text(
          'Are you sure you want to remove all items from this schedule?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
            ),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              ref
                  .read(scheduleCartsProvider.notifier)
                  .clearScheduleCart(scheduleId);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  void _proceedToCheckout(
    BuildContext context,
    WidgetRef ref,
    List<ScheduleCartModel> carts,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CheckoutPageNew()),
    );
  }
}
