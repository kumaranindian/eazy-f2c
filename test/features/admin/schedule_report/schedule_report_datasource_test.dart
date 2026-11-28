import 'package:f2c/features/admin/datasources/schedule_report_datasource.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'schedule_report_test_helpers.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ScheduleReportDataSource dataSource;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    dataSource = ScheduleReportDataSource(firestore: firestore);
  });

  Future<void> addOrder(
    String id,
    DateTime deliveryDate, {
    OrderStatus status = OrderStatus.confirmed,
    bool isDeleted = false,
  }) =>
      firestore.collection('orders').doc(id).set(
            orderDoc(
              reportOrder(
                id,
                [reportItem('p1')],
                status: status,
                deliveryDate: deliveryDate,
              ),
            )..['isDeleted'] = isDeleted,
          );

  test('range includes the whole last day and excludes deleted orders',
      () async {
    await addOrder('before', DateTime(2026, 11, 9, 23, 59));
    await addOrder('start', DateTime(2026, 11, 10));
    await addOrder('lastDayEvening', DateTime(2026, 11, 12, 18, 30));
    await addOrder('after', DateTime(2026, 11, 13));
    await addOrder('deleted', DateTime(2026, 11, 11), isDeleted: true);

    final source = await dataSource.load(
      from: DateTime(2026, 11, 10),
      to: DateTime(2026, 11, 12),
    );

    expect(
      source.orders.map((o) => o.id).toSet(),
      {'start', 'lastDayEvening'},
    );
  });

  test('loads bills of finalized orders in chunks, by orderId field',
      () async {
    // 35 delivered orders forces two whereIn chunks (limit 30).
    for (var i = 0; i < 35; i++) {
      await addOrder(
        'd$i',
        DateTime(2026, 11, 10, 8),
        status: OrderStatus.delivered,
      );
      // Legacy random bill id: must still be found through orderId.
      await firestore
          .collection('bills')
          .doc('legacy-$i')
          .set(reportBill('d$i', [billLine('p1', ordered: 2)]).toFirestore());
    }
    await addOrder('open', DateTime(2026, 11, 10, 8));
    await firestore
        .collection('bills')
        .doc('bill_open')
        .set(reportBill('open', [], status: 'draft').toFirestore());

    final source = await dataSource.load(
      from: DateTime(2026, 11, 10),
      to: DateTime(2026, 11, 10),
    );

    expect(source.orders, hasLength(36));
    expect(source.bills, hasLength(35));
    expect(source.bills.containsKey('open'), isFalse,
        reason: 'unfinalized orders do not need a bill',);
    expect(source.bills['d34']!.items.single.orderedQuantity, 2);
  });
}
