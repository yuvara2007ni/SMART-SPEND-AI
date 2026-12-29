import 'package:flutter_test/flutter_test.dart';
import 'package:smart_spend_ai/core/utils/date_utils_ext.dart';

void main() {
  group('AppDateUtils', () {
    test('calculates days in month accurately including leap years', () {
      expect(AppDateUtils.daysInMonth('2024-02'), 29);
      expect(AppDateUtils.daysInMonth('2026-02'), 28);
      expect(AppDateUtils.daysInMonth('2026-12'), 31);
    });

    test('returns previous month key across year boundary', () {
      expect(AppDateUtils.previousMonthKey('2026-01'), '2025-12');
      expect(AppDateUtils.previousMonthKey('2026-12'), '2026-11');
    });

    test('week starts on Monday and ends on Sunday', () {
      final wed = DateTime(2026, 12, 23); // Wednesday
      expect(AppDateUtils.toIsoDate(AppDateUtils.startOfWeek(wed)), '2026-12-21');
      expect(AppDateUtils.toIsoDate(AppDateUtils.endOfWeek(wed)), '2026-12-27');
    });

    test('elapsed and remaining days include today for current month', () {
      final now = DateTime(2026, 12, 12);
      expect(AppDateUtils.daysElapsedInMonth('2026-12', now: now), 12);
      expect(AppDateUtils.remainingDaysIncludingToday('2026-12', now: now), 20);
    });
  });
}
