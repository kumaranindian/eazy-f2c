import 'package:f2c/features/admin/models/operational_schedule_model.dart';
import 'package:f2c/features/customer/services/schedule_cutoff.dart';
import 'package:flutter_test/flutter_test.dart';

OperationalScheduleModel _schedule({
  required ScheduleRecurrenceType type,
  required DateTime scheduledDate,
  List<int> days = const [],
  DateTime? recurrenceEndDate,
  String endTime = '23:59',
}) {
  return OperationalScheduleModel(
    id: 's1',
    scheduleName: 'Test',
    scheduledDate: scheduledDate,
    startTime: '00:01',
    endTime: endTime,
    branchId: 'b',
    branchName: 'B',
    hubId: 'h',
    hubName: 'H',
    isActive: true,
    isDeleted: false,
    createdAt: DateTime(2026, 12, 1),
    createdBy: 'u',
    recurrenceType: type,
    recurrenceDaysOfWeek: days,
    recurrenceEndDate: recurrenceEndDate,
  );
}

void main() {
  group('ScheduleCutoff weekly Wed-Fri window (19 Dec delivery)', () {
    // Wed 16 Dec 2026 .. Fri 18 Dec 2026, end 23:59.
    final schedule = _schedule(
      type: ScheduleRecurrenceType.weekly,
      scheduledDate: DateTime(2026, 12, 16),
      days: [3, 4, 5],
      recurrenceEndDate: DateTime(2026, 12, 18),
    );

    for (final now in [
      DateTime(2026, 12, 16, 9), // Wed
      DateTime(2026, 12, 17, 9), // Thu (was showing Wed 23 Dec)
      DateTime(2026, 12, 18, 9), // Fri (was showing Thu 24 Dec)
    ]) {
      test('cutoff is Fri 18 Dec 23:59 when now=$now', () {
        expect(
          ScheduleCutoff.cutoffDateTime(schedule, now: now),
          DateTime(2026, 12, 18, 23, 59),
        );
        expect(ScheduleCutoff.isPastCutoff(schedule, now: now), isFalse);
      });
    }

    test('past cutoff after Fri 23:59', () {
      expect(
        ScheduleCutoff.isPastCutoff(schedule, now: DateTime(2026, 12, 19, 0, 5)),
        isTrue,
      );
    });
  });

  group('ScheduleCutoff open-ended weekly windows', () {
    test('Sun+Mon window crossing week boundary', () {
      final schedule = _schedule(
        type: ScheduleRecurrenceType.weekly,
        scheduledDate: DateTime(2026, 12, 1),
        days: [7, 1],
        endTime: '18:00',
      );
      // Sun 20 Dec -> Mon 21 Dec
      expect(
        ScheduleCutoff.cutoffDateTime(schedule, now: DateTime(2026, 12, 20, 10)),
        DateTime(2026, 12, 21, 18),
      );
      // Mon 21 Dec -> still Mon 21 Dec (not next Sunday)
      expect(
        ScheduleCutoff.cutoffDateTime(schedule, now: DateTime(2026, 12, 21, 10)),
        DateTime(2026, 12, 21, 18),
      );
    });

    test('non-ordering day rolls to end of next window', () {
      final schedule = _schedule(
        type: ScheduleRecurrenceType.customDays,
        scheduledDate: DateTime(2026, 12, 1),
        days: [1, 2],
      );
      // Sat 19 Dec -> next window Mon 21 + Tue 22 -> Tue 22
      expect(
        ScheduleCutoff.lastOrderingDate(schedule, now: DateTime(2026, 12, 19)),
        DateTime(2026, 12, 22),
      );
    });

    test('schedule not started yet uses window from start date', () {
      final schedule = _schedule(
        type: ScheduleRecurrenceType.weekly,
        scheduledDate: DateTime(2026, 12, 23), // Wed
        days: [3, 4, 5],
      );
      expect(
        ScheduleCutoff.lastOrderingDate(schedule, now: DateTime(2026, 12, 17)),
        DateTime(2026, 12, 25),
      );
    });
  });

  group('ScheduleCutoff other types', () {
    test('one-time uses scheduled date', () {
      final schedule = _schedule(
        type: ScheduleRecurrenceType.oneTime,
        scheduledDate: DateTime(2026, 12, 17),
        endTime: '20:00',
      );
      expect(
        ScheduleCutoff.cutoffDateTime(schedule, now: DateTime(2026, 12, 17, 8)),
        DateTime(2026, 12, 17, 20),
      );
    });

    test('daily uses today, capped at end date', () {
      final schedule = _schedule(
        type: ScheduleRecurrenceType.daily,
        scheduledDate: DateTime(2026, 12, 10),
        recurrenceEndDate: DateTime(2026, 12, 15),
      );
      expect(
        ScheduleCutoff.lastOrderingDate(schedule, now: DateTime(2026, 12, 12)),
        DateTime(2026, 12, 12),
      );
      expect(
        ScheduleCutoff.lastOrderingDate(schedule, now: DateTime(2026, 12, 17)),
        DateTime(2026, 12, 15),
      );
    });

    test('malformed end time falls back to 23:59', () {
      final schedule = _schedule(
        type: ScheduleRecurrenceType.oneTime,
        scheduledDate: DateTime(2026, 12, 17),
        endTime: 'bad',
      );
      expect(
        ScheduleCutoff.cutoffDateTime(schedule),
        DateTime(2026, 12, 17, 23, 59),
      );
    });
  });
}
