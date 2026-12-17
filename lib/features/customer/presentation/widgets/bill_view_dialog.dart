import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/core/widgets/farmer_group_header.dart';
import 'package:f2c/features/customer/models/bill_model.dart';
import 'package:f2c/features/customer/services/pdf_service.dart';

class BillViewDialog extends StatelessWidget {
  final BillModel bill;

  const BillViewDialog({
    super.key,
    required this.bill,
  });

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Invoice',
      subtitle: bill.billNumber,
      icon: Icons.receipt_long_outlined,
      maxWidth: 820,
      onClose: () => Navigator.of(context).pop(),
      actions: [
        _buildPrintButton(context),
      ],
      child: _buildBillContent(context),
    );
  }

  Widget _buildBillContent(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 560;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInvoiceHeader(context, narrow),
            const SizedBox(height: AppSpacing.xl),
            _buildOrderInfo(constraints.maxWidth),
            const SizedBox(height: AppSpacing.lg),
            _buildCustomerInfo(context),
            const SizedBox(height: AppSpacing.xl),
            _buildItemsTable(context, narrow),
            const SizedBox(height: AppSpacing.xl),
            Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: narrow ? double.infinity : 380,
                ),
                child: _buildTotals(context),
              ),
            ),
            if (bill.packagingNotes != null) ...[
              const SizedBox(height: AppSpacing.xl),
              _buildNotes(context),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Generated: ${DateFormat('dd MMM yyyy, hh:mm a').format(bill.generatedAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      },
    );
  }

  Widget _buildInvoiceHeader(BuildContext context, bool narrow) {
    final theme = Theme.of(context);

    final company = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'F2C - Farm2Community',
          style: theme.textTheme.titleLarge?.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Fresh from Farm to Your Community',
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );

    final billMeta = Column(
      crossAxisAlignment:
          narrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'INVOICE',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          bill.billNumber,
          style: theme.textTheme.titleMedium,
        ),
        if (bill.hasVariations) ...[
          const SizedBox(height: AppSpacing.sm),
          const AppStatusBadge(
            label: 'UPDATED',
            tone: AppTone.warning,
            icon: Icons.edit_note,
          ),
        ],
      ],
    );

    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          company,
          const SizedBox(height: AppSpacing.lg),
          billMeta,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: company),
        const SizedBox(width: AppSpacing.lg),
        billMeta,
      ],
    );
  }

  Widget _buildCustomerInfo(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppFormSectionLabel('Bill To:'),
          Text(
            bill.customerName,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            bill.customerPhone,
            style: theme.textTheme.bodyMedium,
          ),
          if (bill.customerEmail != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              bill.customerEmail!,
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (bill.customerAddress != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              bill.customerAddress!,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderInfo(double maxWidth) {
    final cards = [
      _buildInfoCard(
        'Order Date',
        DateFormat('dd MMM yyyy').format(bill.orderDate),
        Icons.calendar_today_outlined,
      ),
      _buildInfoCard(
        'Delivery Date',
        DateFormat('dd MMM yyyy').format(bill.deliveryDate),
        Icons.local_shipping_outlined,
      ),
      _buildInfoCard(
        'Schedule',
        bill.scheduleName,
        Icons.schedule,
      ),
    ];

    const spacing = AppSpacing.md;
    final columns = maxWidth >= 560 ? 3 : (maxWidth >= 360 ? 2 : 1);
    final cellWidth = (maxWidth - spacing * (columns - 1)) / columns;

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final card in cards) SizedBox(width: cellWidth, child: card),
      ],
    );
  }

  Widget _buildInfoCard(String label, String value, IconData icon) {
    return Container(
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
            children: [
              Icon(icon, size: 16, color: AppColors.textTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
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
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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

  Widget _buildItemsTable(BuildContext context, bool narrow) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Items',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.border),
            borderRadius: AppRadius.mdAll,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!narrow) _buildTableHeader(),
              ...buildFarmerGroupedWidgets(
                bill.items,
                farmerIdOf: (item) => item.farmerId,
                farmerNameOf: (item) => item.farmerName,
                itemBuilder: (item, index) => narrow
                    ? _buildCompactRow(item, index)
                    : _buildTableRow(item, index),
              ).map(
                (widget) => widget is FarmerGroupHeader
                    ? Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        decoration: const BoxDecoration(
                          color: AppColors.primarySubtle,
                          border: Border(
                            top: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: widget,
                      )
                    : widget,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static const TextStyle _headerStyle = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 12,
    color: AppColors.textTertiary,
    letterSpacing: 0.2,
  );

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: AppColors.surfaceMuted,
      child: Row(
        children: [
          const SizedBox(
            width: 32,
            child: Text('#', style: _headerStyle),
          ),
          const Expanded(
            flex: 3,
            child: Text('Product', style: _headerStyle),
          ),
          const Expanded(
            flex: 2,
            child: Text(
              'Ordered',
              style: _headerStyle,
              textAlign: TextAlign.center,
            ),
          ),
          if (bill.hasVariations)
            const Expanded(
              flex: 2,
              child: Text(
                'Actual',
                style: _headerStyle,
                textAlign: TextAlign.center,
              ),
            ),
          const Expanded(
            flex: 2,
            child: Text(
              'Price',
              style: _headerStyle,
              textAlign: TextAlign.right,
            ),
          ),
          const Expanded(
            flex: 2,
            child: Text(
              'Amount',
              style: _headerStyle,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVariationReason(BillItemModel item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: AppRadius.smAll,
      ),
      child: Text(
        item.variationReason!,
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.warning,
        ),
      ),
    );
  }

  Widget _buildTableRow(BillItemModel item, int index) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: AppColors.textTertiary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Farmer: ${item.farmerName}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
                if (item.hasVariation && item.variationReason != null) ...[
                  const SizedBox(height: 4),
                  _buildVariationReason(item),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              item.formattedOrderedQuantity,
              style: TextStyle(
                fontSize: 12,
                color: item.hasVariation
                    ? AppColors.textMuted
                    : AppColors.textPrimary,
                decoration:
                    item.hasVariation ? TextDecoration.lineThrough : null,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          if (bill.hasVariations)
            Expanded(
              flex: 2,
              child: Text(
                item.formattedActualQuantity,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      item.hasVariation ? FontWeight.w700 : FontWeight.normal,
                  color: item.hasVariation
                      ? AppColors.warning
                      : AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(
            flex: 2,
            child: Text(
              '₹${item.finalPrice.toStringAsFixed(2)}/${item.orderedUnit}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '₹${item.finalAmount.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  /// Phone layout of one bill line: the same values as [_buildTableRow],
  /// stacked so nothing is squeezed into narrow columns.
  Widget _buildCompactRow(BillItemModel item, int index) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: AppColors.textTertiary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Farmer: ${item.farmerName}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.formattedOrderedQuantity,
                      style: TextStyle(
                        fontSize: 12,
                        color: item.hasVariation
                            ? AppColors.textMuted
                            : AppColors.textSecondary,
                        decoration: item.hasVariation
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (bill.hasVariations)
                      Text(
                        item.formattedActualQuantity,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: item.hasVariation
                              ? FontWeight.w700
                              : FontWeight.normal,
                          color: item.hasVariation
                              ? AppColors.warning
                              : AppColors.textSecondary,
                        ),
                      ),
                    Text(
                      '× ₹${item.finalPrice.toStringAsFixed(2)}/${item.orderedUnit}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (item.hasVariation && item.variationReason != null) ...[
                  const SizedBox(height: 4),
                  _buildVariationReason(item),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '₹${item.finalAmount.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotals(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Show ordered subtotal if there are variations
          if (bill.hasVariations &&
              bill.actualSubtotal != null &&
              bill.orderedSubtotal != bill.actualSubtotal) ...[
            _buildTotalRow(
              'Ordered Subtotal',
              bill.orderedSubtotal,
              isStrikethrough: true,
              isGrey: true,
            ),
            _buildTotalRow(
              'Packed Subtotal',
              bill.actualSubtotal ?? bill.finalSubtotal,
              isBold: true,
            ),
            const SizedBox(height: 4),
            _buildTotalRow(
              'Items Variation',
              bill.totalVariation ?? 0,
              isVariation: true,
            ),
            const SizedBox(height: 8),
          ] else ...[
            _buildTotalRow('Subtotal', bill.finalSubtotal),
            const SizedBox(height: 8),
          ],
          _buildTotalRow('Delivery Charges', bill.deliveryCharges),
          _buildTotalRow('Cleaning Charges', bill.cleaningCharges),
          const Divider(height: 24),
          _buildTotalRow(
            'Total Amount',
            bill.finalTotal,
            isBold: true,
            isLarge: true,
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: _buildPaymentStatus(),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(
    String label,
    double amount, {
    bool isBold = false,
    bool isLarge = false,
    bool isStrikethrough = false,
    bool isGrey = false,
    bool isVariation = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isLarge ? 17 : 14,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.normal,
                color: isGrey || isStrikethrough
                    ? AppColors.textTertiary
                    : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            '${isVariation && amount > 0 ? '+' : ''}₹${amount.abs().toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: isLarge ? 17 : 14,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: isVariation
                  ? (amount > 0 ? AppColors.error : AppColors.success)
                  : (isLarge
                      ? AppColors.primary
                      : (isGrey || isStrikethrough
                          ? AppColors.textTertiary
                          : AppColors.textPrimary)),
              decoration: isStrikethrough ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentStatus() {
    Color statusColor;
    String statusText;

    switch (bill.paymentStatus) {
      case 'paid':
        statusColor = Colors.green;
        statusText = 'PAID';
        break;
      case 'pending':
        statusColor = Colors.orange;
        statusText = 'PENDING';
        break;
      case 'failed':
        statusColor = Colors.red;
        statusText = 'FAILED';
        break;
      default:
        statusColor = Colors.grey;
        statusText = 'UNKNOWN';
    }

    return AppStatusBadge.fromColor(
      label: bill.paidAt != null
          ? '$statusText • ${DateFormat('dd MMM yyyy').format(bill.paidAt!)}'
          : statusText,
      color: statusColor,
      icon: bill.paymentStatus == 'paid'
          ? Icons.check_circle_outline
          : Icons.access_time,
    );
  }

  Widget _buildNotes(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: AppColors.warning),
              SizedBox(width: 8),
              Text(
                'Packaging Notes',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            bill.packagingNotes!,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrintButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () async {
        try {
          final pdfService = PdfService();
          await pdfService.downloadBillPdf(bill);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Bill opened in new tab. Use browser print (Ctrl+P) to print or save as PDF.',
                ),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 4),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error opening bill: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      },
      icon: const Icon(Icons.print_outlined, size: 20),
      label: const Text('Print / Download Bill'),
    );
  }
}
