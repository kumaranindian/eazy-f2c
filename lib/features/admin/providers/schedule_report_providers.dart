import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/features/admin/datasources/schedule_report_datasource.dart';
import 'package:f2c/features/admin/models/schedule_report_models.dart';
import 'package:f2c/features/admin/services/schedule_report_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Inclusive delivery-date range (whole days) the report is loaded for.
class ReportDateRange {
  ReportDateRange(DateTime from, DateTime to)
      : from = DateTime(from.year, from.month, from.day),
        to = DateTime(to.year, to.month, to.day);

  final DateTime from;
  final DateTime to;

  @override
  bool operator ==(Object other) =>
      other is ReportDateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

final scheduleReportDataSourceProvider = Provider<ScheduleReportDataSource>(
  (ref) => ScheduleReportDataSource(firestore: FirebaseFirestore.instance),
);

/// All report lines for a date range, before UI filters are applied.
final scheduleReportLinesProvider = FutureProvider.autoDispose
    .family<List<ReportLine>, ReportDateRange>((ref, range) async {
  final source = await ref
      .watch(scheduleReportDataSourceProvider)
      .load(from: range.from, to: range.to);
  return ScheduleReportCalculator.buildLines(source.orders, source.bills);
});
