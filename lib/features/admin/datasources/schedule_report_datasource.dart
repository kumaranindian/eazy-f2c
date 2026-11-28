import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/constants/app_constants.dart';
import 'package:f2c/core/exceptions/app_exception.dart';
import 'package:f2c/core/shared/logger/app_logger.dart';
import 'package:f2c/features/customer/models/bill_model.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/services/billing_calculator.dart';

/// Orders of a delivery-date range plus the bills of their finalized orders.
class ScheduleReportSource {
  const ScheduleReportSource({required this.orders, required this.bills});

  final List<OrderModel> orders;

  /// Keyed by order id. Only finalized orders need a bill.
  final Map<String, BillModel> bills;
}

class ScheduleReportDataSource {
  ScheduleReportDataSource({required FirebaseFirestore firestore})
      : _firestore = firestore;

  final FirebaseFirestore _firestore;

  static const _billsCollection = 'bills';

  /// Firestore `whereIn` accepts at most 30 values.
  static const _whereInLimit = 30;

  /// Orders whose delivery date falls on [from]..[to] (both inclusive, whole
  /// days), with the bills needed to recover original ordered quantities.
  Future<ScheduleReportSource> load({
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final start = DateTime(from.year, from.month, from.day);
      final endExclusive = DateTime(to.year, to.month, to.day + 1);
      final snapshot = await _firestore
          .collection(FirestoreCollections.orders)
          .where('isDeleted', isEqualTo: false)
          .where(
            'deliveryDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(start),
          )
          .where('deliveryDate', isLessThan: Timestamp.fromDate(endExclusive))
          .get();

      final orders = <OrderModel>[];
      for (final doc in snapshot.docs) {
        try {
          orders.add(OrderModel.fromFirestore(doc));
        } catch (e, st) {
          // One malformed document must not hide the whole report.
          AppLogger.error('Skipping unreadable order ${doc.id}', e, st);
        }
      }

      final finalizedIds = [
        for (final o in orders)
          if (PackingCalculator.isFinalized(o)) o.id,
      ];
      final bills = await _billsFor(finalizedIds);
      return ScheduleReportSource(orders: orders, bills: bills);
    } on AppException {
      rethrow;
    } catch (e, st) {
      AppLogger.error('Failed to load schedule report', e, st);
      throw AppException.unknown(
        message: 'Failed to load report data. Please try again.',
        originalError: e,
      );
    }
  }

  Future<Map<String, BillModel>> _billsFor(List<String> orderIds) async {
    final chunks = <List<String>>[
      for (var i = 0; i < orderIds.length; i += _whereInLimit)
        orderIds.sublist(
          i,
          i + _whereInLimit > orderIds.length
              ? orderIds.length
              : i + _whereInLimit,
        ),
    ];
    // Query by the orderId field (not the doc id) so bills created before the
    // deterministic `bill_<orderId>` id scheme are found too.
    final snapshots = await Future.wait(
      chunks.map(
        (chunk) => _firestore
            .collection(_billsCollection)
            .where('orderId', whereIn: chunk)
            .get(),
      ),
    );
    final bills = <String, BillModel>{};
    for (final snapshot in snapshots) {
      for (final doc in snapshot.docs) {
        try {
          final bill = BillModel.fromFirestore(doc);
          // Prefer a final bill when an order somehow has several.
          final existing = bills[bill.orderId];
          if (existing == null || bill.status == 'final') {
            bills[bill.orderId] = bill;
          }
        } catch (e, st) {
          AppLogger.error('Skipping unreadable bill ${doc.id}', e, st);
        }
      }
    }
    return bills;
  }
}
