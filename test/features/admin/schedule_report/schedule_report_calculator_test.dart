import 'package:f2c/features/admin/models/schedule_report_models.dart';
import 'package:f2c/features/admin/services/schedule_report_calculator.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'schedule_report_test_helpers.dart';

ReportLine _single(OrderModel order) =>
    ScheduleReportCalculator.buildLines([order], const {}).single;

void main() {
  group('buildLines quantity rules', () {
    test('pending order: ordered is the order quantity, nothing packed', () {
      final line = _single(
        reportOrder('o1', [reportItem('p1', quantity: 2)],
            status: OrderStatus.pending,),
      );
      expect(line.ordered, 2);
      expect(line.packed, 0);
      expect(line.delivered, 0);
      expect(line.outForDelivery, 0);
      expect(line.shortClosed, 0);
      expect(line.balance, 2);
      expect(line.orderedAmount, 200);
      expect(line.deliveredAmount, 0);
      expect(line.deliveryDate, DateTime(2026, 11, 10));
    });

    test('partially packed order shows packed so far', () {
      final line = _single(
        reportOrder(
          'o1',
          [reportItem('p1', quantity: 2, packedQuantity: 1.5)],
          status: OrderStatus.preparing,
        ),
      );
      expect(line.ordered, 2);
      expect(line.packed, 1.5);
      expect(line.delivered, 0);
      expect(line.shortClosed, 0);
    });

    test('item closed short while still preparing counts as short-closed', () {
      final line = _single(
        reportOrder(
          'o1',
          [
            reportItem(
              'p1',
              quantity: 8,
              packedQuantity: 7.92,
              packingClosed: true,
            ),
          ],
          status: OrderStatus.preparing,
        ),
      );
      expect(line.shortClosed, closeTo(0.08, 1e-9));
    });

    test('delivered order uses the bill for the original ordered quantity', () {
      // Finalizing overwrote items[].quantity with the packed 1.8 kg.
      final order = reportOrder(
        'o1',
        [reportItem('p1', quantity: 1.8, packedQuantity: 1.8)],
        status: OrderStatus.delivered,
      );
      final bill = reportBill('o1', [
        billLine('p1', ordered: 2, reason: 'Stock short'),
      ]);
      final line =
          ScheduleReportCalculator.buildLines([order], {'o1': bill}).single;

      expect(line.ordered, 2);
      expect(line.packed, 1.8);
      expect(line.delivered, 1.8);
      expect(line.shortClosed, closeTo(0.2, 1e-9));
      expect(line.balance, closeTo(0.2, 1e-9));
      expect(line.orderedAmount, 200);
      expect(line.deliveredAmount, 180);
      expect(line.fulfilment, closeTo(90, 1e-9));
      expect(line.shortCloseReason, 'Stock short');
      expect(line.orderedFromFallback, isFalse);
    });

    test('extra weight delivered gives a negative balance, no short', () {
      final order = reportOrder(
        'o1',
        [reportItem('p1', quantity: 1.05, packedQuantity: 1.05)],
        status: OrderStatus.delivered,
      );
      final line = ScheduleReportCalculator.buildLines(
        [order],
        {'o1': reportBill('o1', [billLine('p1', ordered: 1)])},
      ).single;
      expect(line.shortClosed, 0);
      expect(line.balance, closeTo(-0.05, 1e-9));
      expect(line.shortCloseReason, isNull);
    });

    test('ready / in transit orders are out for delivery, not delivered', () {
      for (final status in [OrderStatus.ready, OrderStatus.in_transit]) {
        final line = ScheduleReportCalculator.buildLines(
          [
            reportOrder(
              'o1',
              [reportItem('p1', quantity: 3, packedQuantity: 3)],
              status: status,
            ),
          ],
          {'o1': reportBill('o1', [billLine('p1', ordered: 3)])},
        ).single;
        expect(line.outForDelivery, 3, reason: status.name);
        expect(line.delivered, 0, reason: status.name);
        expect(line.balance, 3, reason: status.name);
      }
    });

    test('cancelled order only contributes cancelled quantity', () {
      final line = _single(
        reportOrder(
          'o1',
          [reportItem('p1', quantity: 4)],
          status: OrderStatus.cancelled,
        ),
      );
      expect(line.cancelled, 4);
      expect(line.ordered, 0);
      expect(line.packed, 0);
      expect(line.balance, 0);
      expect(line.orderedAmount, 0);
    });

    test('finalized order without a bill falls back and is flagged', () {
      final line = _single(
        reportOrder(
          'o1',
          [reportItem('p1', quantity: 1.8)],
          status: OrderStatus.delivered,
        ),
      );
      expect(line.ordered, 1.8);
      expect(line.delivered, 1.8);
      expect(line.orderedFromFallback, isTrue);
    });

    test('unfinalized order ignores stale bill quantities', () {
      // Customer edited 2 -> 3 before cutoff; the order is the truth.
      final line = ScheduleReportCalculator.buildLines(
        [
          reportOrder(
            'o1',
            [reportItem('p1', quantity: 3)],
            status: OrderStatus.confirmed,
          ),
        ],
        {
          'o1': reportBill('o1', [billLine('p1', ordered: 2)], status: 'draft'),
        },
      ).single;
      expect(line.ordered, 3);
    });

    test('deleted orders are skipped', () {
      final order = reportOrder('o1', [reportItem('p1')]).copyWith(
        isDeleted: true,
      );
      expect(ScheduleReportCalculator.buildLines([order], {}), isEmpty);
    });
  });

  group('aggregations', () {
    final orders = [
      reportOrder(
        'o1',
        [
          reportItem('p1', quantity: 1, packedQuantity: 1),
          reportItem('p2', quantity: 2, packedQuantity: 2, farmer: 'f2'),
        ],
        status: OrderStatus.delivered,
      ),
      reportOrder(
        'o2',
        [reportItem('p1', quantity: 0.5)],
        status: OrderStatus.confirmed,
      ),
      reportOrder(
        'o3',
        [reportItem('p1', quantity: 2)],
        status: OrderStatus.cancelled,
      ),
      reportOrder(
        'o4',
        [reportItem('p1', quantity: 1)],
        scheduleId: 's2',
        scheduleName: 'Evening Fruits',
        deliveryDate: DateTime(2026, 11, 11),
      ),
    ];
    final bills = {
      'o1': reportBill('o1', [
        billLine('p1', ordered: 1),
        billLine('p2', ordered: 2),
      ]),
    };
    final lines = ScheduleReportCalculator.buildLines(orders, bills);

    test('item-wise sums each product per schedule delivery', () {
      final items = ScheduleReportCalculator.itemWise(lines);
      expect(items, hasLength(3));
      // Newest delivery first.
      expect(items.first.scheduleName, 'Evening Fruits');

      final p1 = items.firstWhere(
        (r) => r.scheduleName == 'Morning Veg' && r.productId == 'p1',
      );
      expect(p1.ordered, 1.5);
      expect(p1.delivered, 1);
      expect(p1.balance, 0.5);
      expect(p1.cancelled, 2);
      expect(p1.orderCount, 2, reason: 'cancelled o3 is not counted');
      expect(p1.fulfilment, closeTo(66.67, 0.01));
    });

    test('schedule summary counts orders by stage', () {
      final summary = ScheduleReportCalculator.scheduleSummary(lines);
      expect(summary, hasLength(2));
      final morning =
          summary.firstWhere((r) => r.scheduleName == 'Morning Veg');
      expect(morning.orderCount, 2);
      expect(morning.deliveredOrders, 1);
      expect(morning.inProgressOrders, 1);
      expect(morning.cancelledOrders, 1);
      expect(morning.productCount, 2);
      expect(morning.orderedAmount, 350);
      expect(morning.deliveredAmount, 300);
      expect(morning.hubs, {'Hub A'});
    });

    test('farmer-wise groups by farmer per schedule, value based', () {
      final farmers = ScheduleReportCalculator.farmerWise(lines);
      final f1Morning = farmers.firstWhere(
        (r) => r.farmerName == 'Farmer f1' && r.scheduleName == 'Morning Veg',
      );
      expect(f1Morning.itemLines, 2);
      expect(f1Morning.deliveredLines, 1);
      expect(f1Morning.orderCount, 2);
      expect(f1Morning.orderedAmount, 150);
      expect(f1Morning.deliveredAmount, 100);
      expect(
        farmers.where((r) => r.farmerName == 'Farmer f2').single.deliveredAmount,
        200,
      );
    });

    test('filters narrow the lines', () {
      List<ReportLine> apply(ScheduleReportFilters f) =>
          lines.where(f.matches).toList();

      expect(apply(const ScheduleReportFilters(farmerId: 'f2')), hasLength(1));
      expect(
        apply(const ScheduleReportFilters(schedule: 'Evening Fruits')),
        hasLength(1),
      );
      expect(
        apply(const ScheduleReportFilters(status: OrderStatus.cancelled)),
        hasLength(1),
      );
      // o1 lines are fully delivered, o3 is cancelled: o2 and o4 remain.
      expect(
        apply(const ScheduleReportFilters(onlyNotFullyDelivered: true))
            .map((l) => l.orderId)
            .toSet(),
        {'o2', 'o4'},
      );
      expect(
        apply(const ScheduleReportFilters(search: 'product p2')),
        hasLength(1),
      );
      expect(const ScheduleReportFilters(hub: 'x', search: ' ').activeCount, 1);
    });
  });

  group('formatting', () {
    test('formatQuantity distinguishes packs from plain units', () {
      expect(ScheduleReportCalculator.formatQuantity(3, '250g'), '3 × 250g');
      expect(ScheduleReportCalculator.formatQuantity(1.25, 'kg'), '1.25 kg');
      expect(ScheduleReportCalculator.formatQuantity(2, 'bunch'), '2 bunch');
      expect(ScheduleReportCalculator.formatQuantity(2, ''), '2');
    });

    test('formatNumber trims zeros and avoids -0', () {
      expect(ScheduleReportCalculator.formatNumber(2), '2');
      expect(ScheduleReportCalculator.formatNumber(0.5), '0.5');
      expect(ScheduleReportCalculator.formatNumber(1.2346), '1.235');
      expect(ScheduleReportCalculator.formatNumber(-0.0001), '0');
      expect(ScheduleReportCalculator.formatNumber(10), '10');
      expect(ScheduleReportCalculator.formatNumber(100), '100');
      expect(ScheduleReportCalculator.formatNumber(10.5), '10.5');
    });
  });
}
