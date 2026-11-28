import 'package:f2c/features/customer/models/order_model.dart';

/// Quantities are held in integer milli-units and money in integer paise so
/// that report totals are exact sums (same convention as BillingCalculator).
double _qty(int milli) => milli / 1000;
double _rupees(int paise) => paise / 100;

/// Delivered / ordered as a percentage, or null when nothing was ordered.
double? fulfilmentPercent(int deliveredMilliOrPaise, int orderedMilliOrPaise) {
  if (orderedMilliOrPaise <= 0) return null;
  return deliveredMilliOrPaise / orderedMilliOrPaise * 100;
}

/// One order item, with ordered / packed / delivered resolved.
///
/// Rules (see ScheduleReportCalculator):
/// * ordered: the customer's original quantity. Finalizing packing overwrites
///   `items[].quantity` with the packed quantity, so for finalized orders the
///   bill's `orderedQuantity` is used.
/// * outForDelivery: final quantity of orders that are Ready / In Transit.
/// * delivered: final quantity of orders that are Delivered.
/// * shortClosed: quantity the packer accepted as missing (never billed).
/// * cancelled: ordered quantity of cancelled orders. Cancelled lines add
///   nothing to the other columns.
class ReportLine {
  const ReportLine({
    required this.orderId,
    required this.customerName,
    required this.apartmentName,
    required this.hubName,
    required this.scheduleId,
    required this.scheduleName,
    required this.deliveryDate,
    required this.status,
    required this.productId,
    required this.productName,
    required this.category,
    required this.farmerId,
    required this.farmerName,
    required this.unit,
    required this.orderedMilli,
    required this.packedMilli,
    required this.outForDeliveryMilli,
    required this.deliveredMilli,
    required this.shortClosedMilli,
    required this.cancelledMilli,
    required this.orderedPaise,
    required this.deliveredPaise,
    required this.orderedFromFallback,
    this.shortCloseReason,
  });

  final String orderId;
  final String customerName;
  final String apartmentName;
  final String hubName;
  final String scheduleId;
  final String scheduleName;

  /// Date only (no time).
  final DateTime deliveryDate;
  final OrderStatus status;
  final String productId;
  final String productName;
  final String category;
  final String farmerId;
  final String farmerName;
  final String unit;

  final int orderedMilli;
  final int packedMilli;
  final int outForDeliveryMilli;
  final int deliveredMilli;
  final int shortClosedMilli;
  final int cancelledMilli;
  final int orderedPaise;
  final int deliveredPaise;

  /// True when the order was finalized but no bill line held the original
  /// quantity, so the (already packed) order quantity had to be used.
  final bool orderedFromFallback;
  final String? shortCloseReason;

  bool get isCancelled => status == OrderStatus.cancelled;

  /// Ordered minus delivered. Negative when more weight was delivered.
  int get balanceMilli => isCancelled ? 0 : orderedMilli - deliveredMilli;

  double get ordered => _qty(orderedMilli);
  double get packed => _qty(packedMilli);
  double get outForDelivery => _qty(outForDeliveryMilli);
  double get delivered => _qty(deliveredMilli);
  double get shortClosed => _qty(shortClosedMilli);
  double get cancelled => _qty(cancelledMilli);
  double get balance => _qty(balanceMilli);
  double get orderedAmount => _rupees(orderedPaise);
  double get deliveredAmount => _rupees(deliveredPaise);
  double? get fulfilment => fulfilmentPercent(deliveredMilli, orderedMilli);
}

/// Shared quantity sums for the aggregated rows.
abstract class _QuantityTotals {
  int orderedMilli = 0;
  int packedMilli = 0;
  int outForDeliveryMilli = 0;
  int deliveredMilli = 0;
  int shortClosedMilli = 0;
  int cancelledMilli = 0;
  int orderedPaise = 0;
  int deliveredPaise = 0;

  void addQuantities(ReportLine line) {
    orderedMilli += line.orderedMilli;
    packedMilli += line.packedMilli;
    outForDeliveryMilli += line.outForDeliveryMilli;
    deliveredMilli += line.deliveredMilli;
    shortClosedMilli += line.shortClosedMilli;
    cancelledMilli += line.cancelledMilli;
    orderedPaise += line.orderedPaise;
    deliveredPaise += line.deliveredPaise;
  }

  int get balanceMilli => orderedMilli - deliveredMilli;
  double get ordered => _qty(orderedMilli);
  double get packed => _qty(packedMilli);
  double get outForDelivery => _qty(outForDeliveryMilli);
  double get delivered => _qty(deliveredMilli);
  double get shortClosed => _qty(shortClosedMilli);
  double get cancelled => _qty(cancelledMilli);
  double get balance => _qty(balanceMilli);
  double get orderedAmount => _rupees(orderedPaise);
  double get deliveredAmount => _rupees(deliveredPaise);
}

/// Item-wise view: one product (in one unit) for one schedule delivery.
class ItemReportRow extends _QuantityTotals {
  ItemReportRow({
    required this.scheduleName,
    required this.deliveryDate,
    required this.productId,
    required this.productName,
    required this.category,
    required this.farmerName,
    required this.unit,
  });

  final String scheduleName;
  final DateTime deliveryDate;
  final String productId;
  final String productName;
  final String category;
  final String farmerName;
  final String unit;

  /// Orders (not cancelled) containing this item.
  final Set<String> orderIds = {};

  int get orderCount => orderIds.length;
  double? get fulfilment => fulfilmentPercent(deliveredMilli, orderedMilli);
}

/// Schedule summary view: one schedule delivery.
class ScheduleSummaryRow {
  ScheduleSummaryRow({
    required this.scheduleName,
    required this.deliveryDate,
  });

  final String scheduleName;
  final DateTime deliveryDate;
  final Set<String> hubs = {};
  final Set<String> _activeOrders = {};
  final Set<String> _inProgressOrders = {};
  final Set<String> _outForDeliveryOrders = {};
  final Set<String> _deliveredOrders = {};
  final Set<String> _cancelledOrders = {};
  final Set<String> _products = {};
  int shortClosedLines = 0;
  int orderedPaise = 0;
  int deliveredPaise = 0;

  void add(ReportLine line) {
    if (line.hubName.isNotEmpty) hubs.add(line.hubName);
    if (line.isCancelled) {
      _cancelledOrders.add(line.orderId);
      return;
    }
    _activeOrders.add(line.orderId);
    _products.add('${line.productId}|${line.unit}');
    switch (line.status) {
      case OrderStatus.delivered:
        _deliveredOrders.add(line.orderId);
      case OrderStatus.ready:
      case OrderStatus.in_transit:
        _outForDeliveryOrders.add(line.orderId);
      default:
        _inProgressOrders.add(line.orderId);
    }
    if (line.shortClosedMilli > 0) shortClosedLines++;
    orderedPaise += line.orderedPaise;
    deliveredPaise += line.deliveredPaise;
  }

  int get orderCount => _activeOrders.length;
  int get inProgressOrders => _inProgressOrders.length;
  int get outForDeliveryOrders => _outForDeliveryOrders.length;
  int get deliveredOrders => _deliveredOrders.length;
  int get cancelledOrders => _cancelledOrders.length;
  int get productCount => _products.length;
  double get orderedAmount => _rupees(orderedPaise);
  double get deliveredAmount => _rupees(deliveredPaise);
  double? get fulfilment => fulfilmentPercent(deliveredPaise, orderedPaise);
}

/// Farmer-wise view: everything ordered from one farmer for one schedule
/// delivery. Different products cannot share a quantity unit, so this view is
/// compared by value (₹) and by item lines.
class FarmerReportRow {
  FarmerReportRow({
    required this.farmerName,
    required this.scheduleName,
    required this.deliveryDate,
  });

  final String farmerName;
  final String scheduleName;
  final DateTime deliveryDate;
  final Set<String> _orders = {};
  final Set<String> _products = {};
  int itemLines = 0;
  int deliveredLines = 0;
  int shortClosedLines = 0;
  int orderedPaise = 0;
  int deliveredPaise = 0;

  void add(ReportLine line) {
    if (line.isCancelled) return;
    _orders.add(line.orderId);
    _products.add('${line.productId}|${line.unit}');
    itemLines++;
    if (line.status == OrderStatus.delivered) deliveredLines++;
    if (line.shortClosedMilli > 0) shortClosedLines++;
    orderedPaise += line.orderedPaise;
    deliveredPaise += line.deliveredPaise;
  }

  int get orderCount => _orders.length;
  int get productCount => _products.length;
  double get orderedAmount => _rupees(orderedPaise);
  double get deliveredAmount => _rupees(deliveredPaise);
  double? get fulfilment => fulfilmentPercent(deliveredPaise, orderedPaise);
}

/// User-chosen filters applied to the loaded lines. `null` means "all".
class ScheduleReportFilters {
  const ScheduleReportFilters({
    this.hub,
    this.schedule,
    this.farmerId,
    this.category,
    this.status,
    this.search = '',
    this.onlyNotFullyDelivered = false,
  });

  final String? hub;
  final String? schedule;
  final String? farmerId;
  final String? category;
  final OrderStatus? status;
  final String search;

  /// Keep only lines where ordered > delivered (cancelled lines excluded).
  final bool onlyNotFullyDelivered;

  bool matches(ReportLine line) {
    if (hub != null && line.hubName != hub) return false;
    if (schedule != null && line.scheduleName != schedule) return false;
    if (farmerId != null && line.farmerId != farmerId) return false;
    if (category != null && line.category != category) return false;
    if (status != null && line.status != status) return false;
    if (onlyNotFullyDelivered && (line.isCancelled || line.balanceMilli <= 0)) {
      return false;
    }
    final query = search.trim().toLowerCase();
    if (query.isNotEmpty &&
        !line.productName.toLowerCase().contains(query) &&
        !line.customerName.toLowerCase().contains(query) &&
        !line.orderId.toLowerCase().contains(query)) {
      return false;
    }
    return true;
  }

  int get activeCount => [
        hub,
        schedule,
        farmerId,
        category,
        status,
        if (search.trim().isNotEmpty) search,
        if (onlyNotFullyDelivered) true,
      ].whereType<Object>().length;
}
