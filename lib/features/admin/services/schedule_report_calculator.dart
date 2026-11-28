import 'dart:math' as math;

import 'package:f2c/features/admin/models/schedule_report_models.dart';
import 'package:f2c/features/customer/models/bill_model.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/services/billing_calculator.dart';

/// Pure logic for the schedule report: turns orders (+ their bills) into
/// item lines, then aggregates them into the report views.
class ScheduleReportCalculator {
  const ScheduleReportCalculator._();

  static const _outForDeliveryStatuses = {
    OrderStatus.ready,
    OrderStatus.in_transit,
  };

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _orUnknown(String? value, String fallback) {
    final v = value?.trim();
    return (v == null || v.isEmpty) ? fallback : v;
  }

  /// One [ReportLine] per order item. [billsByOrderId] supplies the original
  /// ordered quantities for finalized orders.
  static List<ReportLine> buildLines(
    List<OrderModel> orders,
    Map<String, BillModel> billsByOrderId,
  ) {
    final lines = <ReportLine>[];
    for (final order in orders) {
      if (order.isDeleted) continue;
      final finalized = PackingCalculator.isFinalized(order);
      final bill = billsByOrderId[order.id];
      final billItems = <String, BillItemModel>{
        for (final item in bill?.items ?? const <BillItemModel>[])
          item.productId: item,
      };
      final deliveryDate =
          dateOnly(order.deliveryDate ?? order.scheduledDate);

      for (final item in order.items) {
        final billItem = billItems[item.productId];
        final hasBilledOrder =
            billItem != null && billItem.orderedQuantity > 0;

        // Packing finalization overwrites items[].quantity with the packed
        // quantity, so only an unfinalized order still holds the original.
        final orderedQty = finalized && hasBilledOrder
            ? billItem.orderedQuantity
            : item.quantity;
        final orderedPrice = finalized && hasBilledOrder && billItem.orderedPrice > 0
            ? billItem.orderedPrice
            : item.price;
        final orderedMilli = BillingCalculator.toMilli(orderedQty);
        final packedMilli = BillingCalculator.toMilli(
          PackingCalculator.packedQuantityOf(order, item),
        );
        // For a finalized order items[].quantity is the final (billed) one.
        final finalMilli =
            finalized ? BillingCalculator.toMilli(item.quantity) : packedMilli;

        final cancelled = order.status == OrderStatus.cancelled;
        final delivered = order.status == OrderStatus.delivered;
        final outForDelivery = _outForDeliveryStatuses.contains(order.status);

        var shortClosedMilli = 0;
        if (!cancelled && (finalized || item.packingClosed)) {
          shortClosedMilli = math.max(0, orderedMilli - finalMilli);
        }
        final deliveredMilli = delivered ? finalMilli : 0;

        lines.add(
          ReportLine(
            orderId: order.id,
            customerName: order.customerName,
            apartmentName: order.apartmentName,
            hubName: _orUnknown(order.hubName, ''),
            scheduleId: _orUnknown(order.scheduleId, ''),
            scheduleName: _orUnknown(order.scheduleName, 'No schedule'),
            deliveryDate: deliveryDate,
            status: order.status,
            productId: item.productId,
            productName: item.productName,
            category: _orUnknown(item.productCategory, 'Uncategorized'),
            farmerId: _orUnknown(item.farmerId, ''),
            farmerName: _orUnknown(item.farmerName, 'Unknown farmer'),
            unit: item.unit,
            orderedMilli: cancelled ? 0 : orderedMilli,
            packedMilli: cancelled ? 0 : (finalized ? finalMilli : packedMilli),
            outForDeliveryMilli: outForDelivery ? finalMilli : 0,
            deliveredMilli: deliveredMilli,
            shortClosedMilli: shortClosedMilli,
            cancelledMilli: cancelled ? orderedMilli : 0,
            orderedPaise: cancelled
                ? 0
                : BillingCalculator.lineAmountPaise(
                    unitPrice: orderedPrice,
                    quantity: orderedQty,
                  ),
            deliveredPaise: delivered
                ? BillingCalculator.lineAmountPaise(
                    unitPrice: item.price,
                    quantity: BillingCalculator.fromMilli(finalMilli),
                  )
                : 0,
            orderedFromFallback: finalized && !hasBilledOrder,
            shortCloseReason:
                shortClosedMilli > 0 ? billItem?.variationReason : null,
          ),
        );
      }
    }
    lines.sort(_compareLines);
    return lines;
  }

  static int _compareLines(ReportLine a, ReportLine b) {
    final byDate = b.deliveryDate.compareTo(a.deliveryDate);
    if (byDate != 0) return byDate;
    final bySchedule = a.scheduleName.compareTo(b.scheduleName);
    if (bySchedule != 0) return bySchedule;
    final byProduct =
        a.productName.toLowerCase().compareTo(b.productName.toLowerCase());
    if (byProduct != 0) return byProduct;
    return a.customerName.compareTo(b.customerName);
  }

  static String _scheduleKey(ReportLine l) =>
      '${l.scheduleId}|${l.scheduleName}|${l.deliveryDate.toIso8601String()}';

  static int _byDateThenSchedule(
    DateTime aDate,
    String aSchedule,
    DateTime bDate,
    String bSchedule,
  ) {
    final byDate = bDate.compareTo(aDate);
    return byDate != 0 ? byDate : aSchedule.compareTo(bSchedule);
  }

  static List<ScheduleSummaryRow> scheduleSummary(List<ReportLine> lines) {
    final rows = <String, ScheduleSummaryRow>{};
    for (final line in lines) {
      rows
          .putIfAbsent(
            _scheduleKey(line),
            () => ScheduleSummaryRow(
              scheduleName: line.scheduleName,
              deliveryDate: line.deliveryDate,
            ),
          )
          .add(line);
    }
    return rows.values.toList()
      ..sort(
        (a, b) => _byDateThenSchedule(
          a.deliveryDate,
          a.scheduleName,
          b.deliveryDate,
          b.scheduleName,
        ),
      );
  }

  static List<ItemReportRow> itemWise(List<ReportLine> lines) {
    final rows = <String, ItemReportRow>{};
    for (final line in lines) {
      final row = rows.putIfAbsent(
        '${_scheduleKey(line)}|${line.productId}|${line.unit}',
        () => ItemReportRow(
          scheduleName: line.scheduleName,
          deliveryDate: line.deliveryDate,
          productId: line.productId,
          productName: line.productName,
          category: line.category,
          farmerName: line.farmerName,
          unit: line.unit,
        ),
      );
      row.addQuantities(line);
      if (!line.isCancelled) row.orderIds.add(line.orderId);
    }
    return rows.values.toList()
      ..sort((a, b) {
        final bySchedule = _byDateThenSchedule(
          a.deliveryDate,
          a.scheduleName,
          b.deliveryDate,
          b.scheduleName,
        );
        if (bySchedule != 0) return bySchedule;
        return a.productName
            .toLowerCase()
            .compareTo(b.productName.toLowerCase());
      });
  }

  static List<FarmerReportRow> farmerWise(List<ReportLine> lines) {
    final rows = <String, FarmerReportRow>{};
    for (final line in lines) {
      if (line.isCancelled) continue;
      rows
          .putIfAbsent(
            '${_scheduleKey(line)}|${line.farmerId}|${line.farmerName}',
            () => FarmerReportRow(
              farmerName: line.farmerName,
              scheduleName: line.scheduleName,
              deliveryDate: line.deliveryDate,
            ),
          )
          .add(line);
    }
    return rows.values.toList()
      ..sort((a, b) {
        final bySchedule = _byDateThenSchedule(
          a.deliveryDate,
          a.scheduleName,
          b.deliveryDate,
          b.scheduleName,
        );
        if (bySchedule != 0) return bySchedule;
        return a.farmerName
            .toLowerCase()
            .compareTo(b.farmerName.toLowerCase());
      });
  }

  /// Quantity with its unit for display. Pack-style units ("250g", "500ml")
  /// are counts of packs, so they read "3 × 250g"; plain units read "1.25 kg".
  static String formatQuantity(double quantity, String unit) {
    final number = formatNumber(quantity);
    final u = unit.trim();
    if (u.isEmpty) return number;
    if (RegExp(r'^\d').hasMatch(u)) return '$number × $u';
    return '$number $u';
  }

  /// Up to 3 decimals, trailing zeros removed.
  static String formatNumber(double value) {
    if (value.abs() < 0.0005) return '0';
    final fixed = value.toStringAsFixed(3);
    return fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
        : fixed;
  }
}
