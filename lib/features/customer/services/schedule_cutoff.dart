import 'package:f2c/features/admin/models/operational_schedule_model.dart';

/// Single source of truth for when ordering closes for a schedule.
///
/// Used by the customer dashboard (Order by / time-left badge / lock) and by
/// the schedule cart (the `cutoffDateTime` saved on orders), so both always
/// agree.
class ScheduleCutoff {
  ScheduleCutoff._();

  /// The last day ordering is open in the current (or next) ordering window.
  ///
  /// For weekly / custom-days schedules the ordering days form windows of
  /// consecutive days (e.g. Wed+Thu+Fri, or Sun+Mon across the week
  /// boundary). The cutoff is the LAST day of the window containing today —
  /// or of the next window if today is not an ordering day — and never later
  /// than `recurrenceEndDate`.
  static DateTime lastOrderingDate(
    OperationalScheduleModel schedule, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = _dateOnly(current);
    final startDate = _dateOnly(schedule.scheduledDate);
    final endDate = schedule.recurrenceEndDate != null
        ? _dateOnly(schedule.recurrenceEndDate!)
        : null;
    final from = today.isBefore(startDate) ? startDate : today;

    switch (schedule.recurrenceType) {
      case ScheduleRecurrenceType.oneTime:
        return startDate;

      case ScheduleRecurrenceType.daily:
        return _capAtEnd(from, endDate);

      case ScheduleRecurrenceType.weekly:
      case ScheduleRecurrenceType.customDays:
        // Dart weekday convention: 1=Monday ... 7=Sunday (same as stored).
        final days = schedule.recurrenceDaysOfWeek
            .where((d) => d >= 1 && d <= 7)
            .toSet();
        if (days.isEmpty) {
          return startDate;
        }

        // Every day is an ordering day: there is no gap to end a window,
        // so the schedule's end date is the cutoff (or each day on its own
        // if it is open-ended).
        if (days.length == 7) {
          return endDate ?? from;
        }

        // First ordering day on or after `from`.
        var cutoff = from;
        while (!days.contains(cutoff.weekday)) {
          cutoff = _addDays(cutoff, 1);
        }

        // Walk forward through consecutive ordering days to the window's end.
        while (true) {
          final next = _addDays(cutoff, 1);
          if (!days.contains(next.weekday)) break;
          if (endDate != null && next.isAfter(endDate)) break;
          cutoff = next;
        }

        return _capAtEnd(cutoff, endDate);
    }
  }

  /// [lastOrderingDate] combined with the schedule's ordering `endTime`.
  static DateTime cutoffDateTime(
    OperationalScheduleModel schedule, {
    DateTime? now,
  }) {
    final date = lastOrderingDate(schedule, now: now);
    final time = _parseTime(schedule.endTime);
    return DateTime(date.year, date.month, date.day, time.$1, time.$2);
  }

  /// Whether ordering for [schedule] has closed.
  static bool isPastCutoff(
    OperationalScheduleModel schedule, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    return current.isAfter(cutoffDateTime(schedule, now: current));
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // Calendar-day add (safe across DST changes, unlike Duration(days: n)).
  static DateTime _addDays(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n);

  static DateTime _capAtEnd(DateTime date, DateTime? endDate) =>
      endDate != null && date.isAfter(endDate) ? endDate : date;

  /// Parses "HH:mm"; falls back to end of day (23:59) if malformed.
  static (int, int) _parseTime(String value) {
    final parts = value.split(':');
    if (parts.length >= 2) {
      final hour = int.tryParse(parts[0].trim());
      final minute = int.tryParse(parts[1].trim());
      if (hour != null &&
          minute != null &&
          hour >= 0 &&
          hour <= 23 &&
          minute >= 0 &&
          minute <= 59) {
        return (hour, minute);
      }
    }
    return (23, 59);
  }
}
