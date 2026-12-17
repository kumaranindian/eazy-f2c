import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/farmer_group_header.dart';
import 'package:f2c/features/admin/services/whatsapp_notification_service.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/presentation/widgets/bill_view_dialog.dart';
import 'package:f2c/features/customer/services/bill_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Badge tone for an order status, shared by the admin orders table and the
/// order dialogs so a status always reads the same colour.
AppTone adminOrderStatusTone(OrderStatus status) {
  switch (status) {
    case OrderStatus.pending:
      return AppTone.warning;
    case OrderStatus.confirmed:
      return AppTone.info;
    case OrderStatus.preparing:
      return const AppTone(_packingTeal, Color(0xFFCCFBF1));
    case OrderStatus.ready:
      return AppTone.purple;
    case OrderStatus.in_transit:
      return AppTone.accent;
    case OrderStatus.delivered:
      return AppTone.success;
    case OrderStatus.cancelled:
      return AppTone.error;
  }
}

const Color _whatsAppGreen = Color(0xFF25D366);
const Color _packingTeal = Color(0xFF0D9488);

class OrderDetailsDialog extends StatelessWidget {
  final OrderModel order;

  const OrderDetailsDialog({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final showWhatsApp = order.status == OrderStatus.ready ||
        order.status == OrderStatus.in_transit ||
        order.status == OrderStatus.delivered;

    final whatsAppButton = OutlinedButton.icon(
      onPressed: () => _sendWhatsAppNotification(context),
      icon: const Icon(Icons.send_outlined, size: 18, color: _whatsAppGreen),
      label: const Text('WhatsApp'),
    );

    final viewBillButton = ElevatedButton.icon(
      onPressed: () => _viewBill(context),
      icon: const Icon(Icons.receipt_outlined, size: 18),
      label: const Text('View Bill'),
    );

    return AppDialog(
      title: 'Order #${order.id.substring(0, 8).toUpperCase()}',
      subtitle: order.customerName,
      icon: Icons.receipt_long_outlined,
      iconTone: AppTone.info,
      maxWidth: 880,
      actions: [
        if (showWhatsApp) whatsAppButton,
        viewBillButton,
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 640;

          final timeline = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppFormSectionLabel('Status timeline'),
              _buildVerticalTimeline(),
            ],
          );

          final itemsAndAddress = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppFormSectionLabel('Order items'),
              _buildOrderItems(),
              const SizedBox(height: AppSpacing.md),
              _buildTotals(context),
              const SizedBox(height: AppSpacing.xl),
              const AppFormSectionLabel('Delivery address'),
              _buildAddress(context),
            ],
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildOrderInfo(context),
              const SizedBox(height: AppSpacing.xl),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: timeline),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(flex: 3, child: itemsAndAddress),
                  ],
                )
              else ...[
                itemsAndAddress,
                const SizedBox(height: AppSpacing.xl),
                timeline,
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildOrderInfo(BuildContext context) {
    final entries = <MapEntry<String, Widget>>[
      MapEntry('Customer', _infoValue(context, order.customerName)),
      MapEntry(
        'Status',
        Align(
          alignment: Alignment.centerLeft,
          child: AppStatusBadge(
            label: order.status.displayName,
            tone: adminOrderStatusTone(order.status),
          ),
        ),
      ),
      if (order.scheduleId != null || order.scheduleName != null)
        MapEntry(
          'Schedule',
          _infoValue(context, order.scheduleName ?? order.scheduleId ?? 'N/A'),
        ),
      if (order.hubName != null)
        MapEntry('HUB', _infoValue(context, order.hubName!)),
      if (order.deliveryDate != null)
        MapEntry(
          'Delivery Date',
          _infoValue(
            context,
            '${DateFormat('dd MMM yyyy').format(order.deliveryDate!)}${order.deliveryTimeSlot != null ? ', ${order.deliveryTimeSlot}' : ''}',
          ),
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: AppFormGrid(
        columns: 3,
        minColumnWidth: 160,
        runSpacing: AppSpacing.md,
        children: [
          for (final entry in entries)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                entry.value,
              ],
            ),
        ],
      ),
    );
  }

  Widget _infoValue(BuildContext context, String value) {
    return Text(
      value,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
    );
  }

  Widget _buildTotals(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: AppColors.primarySubtle,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.primarySoft),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Total Amount',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                '₹${order.totalAmount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddress(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.location_on_outlined,
            size: 18,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            order.deliveryAddress ?? 'N/A',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalTimeline() {
    final timelineItems = _buildTimelineItems();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < timelineItems.length; index++)
          _buildTimelineEntry(
            timelineItems[index],
            isLast: index == timelineItems.length - 1,
          ),
      ],
    );
  }

  Widget _buildTimelineEntry(Map<String, dynamic> item, {required bool isLast}) {
    final completed = item['completed'] as bool;
    final color = item['color'] as Color;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: completed
                        ? color.withValues(alpha: 0.12)
                        : AppColors.neutralSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: completed ? color : AppColors.border,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    item['icon'] as IconData,
                    color: completed ? color : AppColors.textMuted,
                    size: 16,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: completed ? color.withValues(alpha: 0.4) : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                top: 5,
                bottom: isLast ? 0 : AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item['label'] as String,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: completed ? AppColors.textPrimary : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item['time'] != null
                        ? DateFormat('dd MMM yyyy, HH:mm').format(item['time'])
                        : 'Pending',
                    style: TextStyle(
                      fontSize: 12,
                      color: item['time'] != null
                          ? AppColors.textTertiary
                          : AppColors.textMuted,
                      fontStyle: item['time'] != null
                          ? FontStyle.normal
                          : FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _buildTimelineItems() {
    final timelineItems = <Map<String, dynamic>>[];

    // Ordered
    timelineItems.add({
      'label': 'Ordered',
      'time': order.createdAt,
      'icon': Icons.shopping_cart,
      'color': AppColors.info,
      'completed': true,
    });

    // Confirmed
    if (order.confirmedAt != null) {
      timelineItems.add({
        'label': 'Confirmed',
        'time': order.confirmedAt,
        'icon': Icons.check_circle,
        'color': AppColors.info,
        'completed': true,
      });
    } else if (order.status == OrderStatus.confirmed || order.status == OrderStatus.pending) {
      timelineItems.add({
        'label': 'Confirmed',
        'time': null,
        'icon': Icons.check_circle_outline,
        'color': AppColors.textMuted,
        'completed': false,
      });
    }

    // Packing Started
    if (order.preparingAt != null) {
      timelineItems.add({
        'label': 'Packing Started',
        'time': order.preparingAt,
        'icon': Icons.inventory_2,
        'color': _packingTeal,
        'completed': true,
      });
    } else if (order.status == OrderStatus.preparing) {
      timelineItems.add({
        'label': 'Packing Started',
        'time': order.preparingAt,
        'icon': Icons.inventory_2,
        'color': _packingTeal,
        'completed': true,
      });
    } else if (order.status == OrderStatus.confirmed || order.status == OrderStatus.pending) {
      timelineItems.add({
        'label': 'Packing Started',
        'time': null,
        'icon': Icons.inventory_2_outlined,
        'color': AppColors.textMuted,
        'completed': false,
      });
    }

    // Packed
    if (order.readyAt != null) {
      timelineItems.add({
        'label': 'Packed',
        'time': order.readyAt,
        'icon': Icons.check_box,
        'color': AppColors.purple,
        'completed': true,
      });
    } else if (order.status == OrderStatus.ready) {
      timelineItems.add({
        'label': 'Packed',
        'time': order.readyAt,
        'icon': Icons.check_box,
        'color': AppColors.purple,
        'completed': true,
      });
    } else if (order.status == OrderStatus.preparing || order.status == OrderStatus.confirmed || order.status == OrderStatus.pending) {
      timelineItems.add({
        'label': 'Packed',
        'time': null,
        'icon': Icons.check_box_outline_blank,
        'color': AppColors.textMuted,
        'completed': false,
      });
    }

    // In Transit
    if (order.inTransitAt != null) {
      timelineItems.add({
        'label': 'In Transit',
        'time': order.inTransitAt,
        'icon': Icons.local_shipping,
        'color': AppColors.accent,
        'completed': true,
      });
    } else if (order.status == OrderStatus.in_transit) {
      timelineItems.add({
        'label': 'In Transit',
        'time': order.inTransitAt,
        'icon': Icons.local_shipping,
        'color': AppColors.accent,
        'completed': true,
      });
    } else if (order.status == OrderStatus.ready || order.status == OrderStatus.preparing || order.status == OrderStatus.confirmed || order.status == OrderStatus.pending) {
      timelineItems.add({
        'label': 'In Transit',
        'time': null,
        'icon': Icons.local_shipping_outlined,
        'color': AppColors.textMuted,
        'completed': false,
      });
    }

    // Delivered
    if (order.deliveredAt != null) {
      timelineItems.add({
        'label': 'Delivered',
        'time': order.deliveredAt,
        'icon': Icons.check_circle,
        'color': AppColors.success,
        'completed': true,
      });
    } else if (order.status == OrderStatus.delivered) {
      timelineItems.add({
        'label': 'Delivered',
        'time': order.deliveredAt,
        'icon': Icons.check_circle,
        'color': AppColors.success,
        'completed': true,
      });
    } else if (order.status == OrderStatus.in_transit || order.status == OrderStatus.ready || order.status == OrderStatus.preparing || order.status == OrderStatus.confirmed || order.status == OrderStatus.pending) {
      timelineItems.add({
        'label': 'Delivered',
        'time': null,
        'icon': Icons.check_circle_outline,
        'color': AppColors.textMuted,
        'completed': false,
      });
    }

    // Cancelled
    if (order.cancelledAt != null) {
      timelineItems.add({
        'label': 'Cancelled',
        'time': order.cancelledAt,
        'icon': Icons.cancel,
        'color': AppColors.error,
        'completed': true,
      });
    }

    return timelineItems;
  }

  Widget _buildOrderItems() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Wide enough for a 4-column table; otherwise each item stacks its
        // quantity/price under the product name.
        final asTable = constraints.maxWidth >= 420;

        Widget itemRow(OrderItem item) {
          final amount = '₹${(item.quantity * item.price).toStringAsFixed(2)}';
          final unitPrice = '₹${item.price.toStringAsFixed(2)}/${item.unit}';

          if (asTable) {
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item.formattedQuantity,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      unitPrice,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      amount,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.formattedQuantity}  ×  $unitPrice',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  amount,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }

        Widget headerCell(String text, {int flex = 1, TextAlign? align}) {
          return Expanded(
            flex: flex,
            child: Text(
              text.toUpperCase(),
              textAlign: align,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: AppColors.textTertiary,
              ),
            ),
          );
        }

        final grouped = buildFarmerGroupedWidgets(
          order.items,
          farmerIdOf: (item) => item.farmerId,
          farmerNameOf: (item) => item.farmerName,
          itemBuilder: (item, _) => itemRow(item),
        );

        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (asTable)
                Container(
                  color: AppColors.surfaceMuted,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      headerCell('Product', flex: 3),
                      headerCell('Qty', align: TextAlign.center),
                      headerCell('Price', align: TextAlign.right),
                      headerCell('Amount', align: TextAlign.right),
                    ],
                  ),
                ),
              for (final entry in grouped)
                entry is FarmerGroupHeader
                    ? Container(
                        color: AppColors.surfaceMuted,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          0,
                        ),
                        child: entry,
                      )
                    : entry,
            ],
          ),
        );
      },
    );
  }

  Future<void> _viewBill(BuildContext context) async {
    try {
      final billService = BillService();
      // Refresh a draft bill from the persisted order; final bills are kept as-is.
      final syncedBill = await billService.syncDraftBillWithOrder(
        orderId: order.id,
        updatedBy: FirebaseAuth.instance.currentUser?.uid ?? 'admin',
      );
      
      // Orders saved without a bill (failed bill step, or placed before
      // billing existed) get one created from the order the first time an
      // admin opens it.
      final bill = syncedBill ??
          await billService.getOrCreateBillForOrder(
            order: order,
            createdBy: FirebaseAuth.instance.currentUser?.uid ?? 'admin',
          );

      if (bill == null) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bill not found for this order'),
            backgroundColor: AppColors.warning,
          ),
        );
        return;
      }
      
      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (context) => BillViewDialog(bill: bill),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading bill: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _sendWhatsAppNotification(BuildContext context) async {
    // Get customer phone from Firestore
    String? customerPhone;
    try {
      final customerDoc = await FirebaseFirestore.instance
          .collection('customers')
          .doc(order.customerId)
          .get();
      
      if (customerDoc.exists) {
        customerPhone = customerDoc.data()?['phone'] as String?;
      }
    } catch (e) {
      print('Error fetching customer phone: $e');
    }

    // Show confirmation dialog with options
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: 'Send WhatsApp Notification',
        icon: Icons.send_outlined,
        iconTone: const AppTone(_whatsAppGreen, Color(0xFFDCFCE7)),
        maxWidth: 480,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.send, size: 16),
            label: const Text('Send'),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Send order notification to ${order.customerName}?',
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(
                  Icons.phone_outlined,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Phone: ${customerPhone ?? "Not available"}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'The message will include:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: AppSpacing.sm),
                  Text(
                    '• Order status and details',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  Text(
                    '• Items list',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  Text(
                    '• Bill summary (if available)',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  Text(
                    '• Delivery information',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (result != true || !context.mounted) return;

    // Check if phone number is available
    if (customerPhone == null || customerPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Customer phone number not available'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    try {
      // Show loading
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 12),
              Text('Opening WhatsApp...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Send notification
      final whatsappService = WhatsAppNotificationService();
      final success = await whatsappService.sendPackedOrderNotification(
        order: order,
        customerPhone: customerPhone,
        customerName: order.customerName,
        includeBill: true,
      );

      if (!context.mounted) return;
      
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('WhatsApp opened successfully!'),
              ],
            ),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to open WhatsApp'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}
