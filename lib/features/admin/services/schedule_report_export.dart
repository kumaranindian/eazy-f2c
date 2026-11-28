import 'dart:convert';
import 'dart:typed_data';

import 'package:f2c/core/shared/utils/xlsx_writer.dart';
import 'package:f2c/features/admin/models/schedule_report_models.dart';
import 'package:f2c/features/admin/services/schedule_report_calculator.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:intl/intl.dart';

/// The four report views, in tab order.
enum ScheduleReportTab {
  summary('Schedule Summary', 'schedule_summary'),
  items('Item-wise', 'item_wise'),
  farmers('Farmer-wise', 'farmer_wise'),
  orderLines('Order Lines', 'order_lines');

  const ScheduleReportTab(this.label, this.fileSlug);
  final String label;
  final String fileSlug;
}

/// Filtered lines plus every aggregated view built from them.
class ScheduleReportView {
  ScheduleReportView(this.lines)
      : summary = ScheduleReportCalculator.scheduleSummary(lines),
        items = ScheduleReportCalculator.itemWise(lines),
        farmers = ScheduleReportCalculator.farmerWise(lines);

  final List<ReportLine> lines;
  final List<ScheduleSummaryRow> summary;
  final List<ItemReportRow> items;
  final List<FarmerReportRow> farmers;

  int get orderedPaise =>
      lines.fold(0, (sum, l) => sum + l.orderedPaise);
  int get deliveredPaise =>
      lines.fold(0, (sum, l) => sum + l.deliveredPaise);
  int get shortClosedLines =>
      lines.where((l) => l.shortClosedMilli > 0).length;
  int get fallbackLines => lines.where((l) => l.orderedFromFallback).length;
  Set<String> get activeOrderIds =>
      {for (final l in lines) if (!l.isCancelled) l.orderId};
  Set<String> get deliveredOrderIds => {
        for (final l in lines)
          if (l.status == OrderStatus.delivered) l.orderId,
      };
  Set<String> get cancelledOrderIds =>
      {for (final l in lines) if (l.isCancelled) l.orderId};
}

/// A table ready for export: headers, typed rows and an optional totals row.
class ReportTable {
  const ReportTable({
    required this.title,
    required this.headers,
    required this.rows,
    this.footer,
  });

  final String title;
  final List<String> headers;
  final List<List<Object?>> rows;
  final List<Object?>? footer;
}

/// Builds the downloadable files for the schedule report.
class ScheduleReportExport {
  const ScheduleReportExport._();

  static final _dateFormat = DateFormat('dd-MMM-yyyy');

  static double _round(double value, [int decimals = 3]) =>
      double.parse(value.toStringAsFixed(decimals));

  static double? _pct(double? value) => value == null ? null : _round(value, 1);

  static ReportTable table(ScheduleReportTab tab, ScheduleReportView view) {
    switch (tab) {
      case ScheduleReportTab.summary:
        return _summaryTable(view);
      case ScheduleReportTab.items:
        return _itemsTable(view);
      case ScheduleReportTab.farmers:
        return _farmersTable(view);
      case ScheduleReportTab.orderLines:
        return _orderLinesTable(view);
    }
  }

  static ReportTable _summaryTable(ScheduleReportView view) {
    final rows = view.summary;
    final ordered = rows.fold(0, (s, r) => s + r.orderedPaise);
    final delivered = rows.fold(0, (s, r) => s + r.deliveredPaise);
    return ReportTable(
      title: ScheduleReportTab.summary.label,
      headers: const [
        'Delivery Date',
        'Schedule',
        'Hub',
        'Orders',
        'In Progress',
        'Out for Delivery',
        'Delivered',
        'Cancelled',
        'Products',
        'Short-closed Lines',
        'Ordered Value (₹)',
        'Delivered Value (₹)',
        'Fulfilment % (value)',
      ],
      rows: [
        for (final r in rows)
          [
            r.deliveryDate,
            r.scheduleName,
            (r.hubs.toList()..sort()).join(', '),
            r.orderCount,
            r.inProgressOrders,
            r.outForDeliveryOrders,
            r.deliveredOrders,
            r.cancelledOrders,
            r.productCount,
            r.shortClosedLines,
            r.orderedAmount,
            r.deliveredAmount,
            _pct(r.fulfilment),
          ],
      ],
      footer: [
        'Total',
        null,
        null,
        rows.fold<int>(0, (s, r) => s + r.orderCount),
        rows.fold<int>(0, (s, r) => s + r.inProgressOrders),
        rows.fold<int>(0, (s, r) => s + r.outForDeliveryOrders),
        rows.fold<int>(0, (s, r) => s + r.deliveredOrders),
        rows.fold<int>(0, (s, r) => s + r.cancelledOrders),
        null,
        rows.fold<int>(0, (s, r) => s + r.shortClosedLines),
        ordered / 100,
        delivered / 100,
        _pct(fulfilmentPercent(delivered, ordered)),
      ],
    );
  }

  static ReportTable _itemsTable(ScheduleReportView view) {
    final rows = view.items;
    final ordered = rows.fold(0, (s, r) => s + r.orderedPaise);
    final delivered = rows.fold(0, (s, r) => s + r.deliveredPaise);
    return ReportTable(
      title: ScheduleReportTab.items.label,
      headers: const [
        'Delivery Date',
        'Schedule',
        'Product',
        'Category',
        'Farmer',
        'Unit',
        'Orders',
        'Ordered Qty',
        'Packed Qty',
        'Out for Delivery Qty',
        'Delivered Qty',
        'Short-closed Qty',
        'Balance Qty (Ordered - Delivered)',
        'Fulfilment % (qty)',
        'Cancelled Qty',
        'Ordered Value (₹)',
        'Delivered Value (₹)',
      ],
      rows: [
        for (final r in rows)
          [
            r.deliveryDate,
            r.scheduleName,
            r.productName,
            r.category,
            r.farmerName,
            r.unit,
            r.orderCount,
            _round(r.ordered),
            _round(r.packed),
            _round(r.outForDelivery),
            _round(r.delivered),
            _round(r.shortClosed),
            _round(r.balance),
            _pct(r.fulfilment),
            _round(r.cancelled),
            r.orderedAmount,
            r.deliveredAmount,
          ],
      ],
      // Quantities in different units cannot be summed; only values are.
      footer: [
        'Total',
        for (var i = 0; i < 14; i++) null,
        ordered / 100,
        delivered / 100,
      ],
    );
  }

  static ReportTable _farmersTable(ScheduleReportView view) {
    final rows = view.farmers;
    final ordered = rows.fold(0, (s, r) => s + r.orderedPaise);
    final delivered = rows.fold(0, (s, r) => s + r.deliveredPaise);
    return ReportTable(
      title: ScheduleReportTab.farmers.label,
      headers: const [
        'Delivery Date',
        'Schedule',
        'Farmer',
        'Products',
        'Orders',
        'Item Lines',
        'Delivered Lines',
        'Short-closed Lines',
        'Ordered Value (₹)',
        'Delivered Value (₹)',
        'Fulfilment % (value)',
      ],
      rows: [
        for (final r in rows)
          [
            r.deliveryDate,
            r.scheduleName,
            r.farmerName,
            r.productCount,
            r.orderCount,
            r.itemLines,
            r.deliveredLines,
            r.shortClosedLines,
            r.orderedAmount,
            r.deliveredAmount,
            _pct(r.fulfilment),
          ],
      ],
      footer: [
        'Total',
        null,
        null,
        null,
        null,
        rows.fold<int>(0, (s, r) => s + r.itemLines),
        rows.fold<int>(0, (s, r) => s + r.deliveredLines),
        rows.fold<int>(0, (s, r) => s + r.shortClosedLines),
        ordered / 100,
        delivered / 100,
        _pct(fulfilmentPercent(delivered, ordered)),
      ],
    );
  }

  static ReportTable _orderLinesTable(ScheduleReportView view) {
    final rows = view.lines;
    return ReportTable(
      title: ScheduleReportTab.orderLines.label,
      headers: const [
        'Delivery Date',
        'Schedule',
        'Hub',
        'Order ID',
        'Customer',
        'Apartment',
        'Order Status',
        'Product',
        'Category',
        'Farmer',
        'Unit',
        'Ordered Qty',
        'Packed Qty',
        'Out for Delivery Qty',
        'Delivered Qty',
        'Short-closed Qty',
        'Balance Qty',
        'Cancelled Qty',
        'Ordered Value (₹)',
        'Delivered Value (₹)',
        'Short-close Reason',
        'Note',
      ],
      rows: [
        for (final l in rows)
          [
            l.deliveryDate,
            l.scheduleName,
            l.hubName,
            l.orderId,
            l.customerName,
            l.apartmentName,
            l.status.displayName,
            l.productName,
            l.category,
            l.farmerName,
            l.unit,
            _round(l.ordered),
            _round(l.packed),
            _round(l.outForDelivery),
            _round(l.delivered),
            _round(l.shortClosed),
            _round(l.balance),
            _round(l.cancelled),
            l.orderedAmount,
            l.deliveredAmount,
            l.shortCloseReason ?? '',
            l.orderedFromFallback
                ? 'Original ordered qty not found on bill; packed qty shown'
                : '',
          ],
      ],
    );
  }

  /// A full workbook: a sheet per view plus a "Report Info" sheet that records
  /// the filters and how the numbers are derived.
  static Uint8List workbook(
    ScheduleReportView view, {
    required List<MapEntry<String, String>> filterSummary,
    DateTime? generatedAt,
  }) {
    final sheets = <XlsxSheet>[
      for (final tab in ScheduleReportTab.values)
        _toSheet(table(tab, view)),
      XlsxSheet(
        name: 'Report Info',
        headers: const ['Field', 'Value'],
        rows: [
          [
            'Generated at',
            DateFormat('dd-MMM-yyyy HH:mm').format(generatedAt ?? DateTime.now()),
          ],
          for (final f in filterSummary) [f.key, f.value],
          ['Item lines', view.lines.length],
          [
            'Ordered Qty',
            'Original quantity the customer ordered (from the bill once packing is finalized).',
          ],
          ['Packed Qty', 'Quantity packed so far (final weighed quantity once finalized).'],
          ['Out for Delivery Qty', 'Final quantity of orders that are Ready or In Transit.'],
          ['Delivered Qty', 'Final quantity of orders marked Delivered.'],
          ['Short-closed Qty', 'Quantity the packer accepted as missing; it is not billed.'],
          ['Balance Qty', 'Ordered minus Delivered. Negative means more weight was delivered.'],
          ['Cancelled Qty', 'Ordered quantity of cancelled orders (excluded from all other columns).'],
        ],
        columnWidths: const [24, 90],
      ),
    ];
    return XlsxWriter.build(sheets);
  }

  static XlsxSheet _toSheet(ReportTable t) => XlsxSheet(
        name: t.title,
        headers: t.headers,
        rows: t.rows,
        footer: t.footer,
      );

  /// CSV for one view, UTF-8 with BOM so Excel opens ₹ and Tamil names right.
  static Uint8List csv(ScheduleReportTab tab, ScheduleReportView view) {
    final t = table(tab, view);
    final buffer = StringBuffer('﻿')..writeln(_csvRow(t.headers));
    for (final row in t.rows) {
      buffer.writeln(_csvRow(row));
    }
    if (t.footer != null) buffer.writeln(_csvRow(t.footer!));
    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  static String _csvRow(List<Object?> values) =>
      values.map(_csvCell).join(',');

  static String _csvCell(Object? value) {
    if (value == null) return '';
    if (value is DateTime) return _dateFormat.format(value);
    if (value is double && value.isFinite && value == value.truncateToDouble()) {
      return value.toInt().toString();
    }
    if (value is num) return value.toString();
    final text = value.toString();
    final needsQuotes = text.contains(RegExp(r'[",\r\n]')) ||
        // Neutralise spreadsheet formula injection from free-text fields.
        text.startsWith(RegExp(r'[=+\-@]'));
    if (!needsQuotes) return text;
    final safe = text.startsWith(RegExp(r'[=+\-@]')) ? "'$text" : text;
    return '"${safe.replaceAll('"', '""')}"';
  }
}
