import 'package:intl/intl.dart';

/// Date and calendar-month utilities using consistent ISO-like keys:
/// - Day key:   YYYY-MM-DD
/// - Month key: YYYY-MM
class AppDateUtils {
  AppDateUtils._();

  static final DateFormat _isoDay = DateFormat('yyyy-MM-dd');
  static final DateFormat _isoMonth = DateFormat('yyyy-MM');
  static final DateFormat _displayDay = DateFormat('dd MMM yyyy');
  static final DateFormat _displayMonth = DateFormat('MMMM yyyy');
  static final DateFormat _shortDay = DateFormat('EEE, dd MMM');

  static String toIsoDate(DateTime date) => _isoDay.format(date);

  static String toMonthKey(DateTime date) => _isoMonth.format(date);

  static DateTime parseIsoDate(String value) => DateTime.parse(value);

  static String formatDisplayDate(String isoDate) =>
      _displayDay.format(parseIsoDate(isoDate));

  static String formatShortDate(String isoDate) =>
      _shortDay.format(parseIsoDate(isoDate));

  static String formatDisplayMonth(String monthKey) {
    final dt = DateTime.parse('$monthKey-01');
    return _displayMonth.format(dt);
  }

  static String todayKey() => toIsoDate(DateTime.now());

  static String currentMonthKey() => toMonthKey(DateTime.now());

  /// Returns true if [date] is strictly after today (ignoring time of day).
  static bool isFutureDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return target.isAfter(today);
  }

  static int daysInMonth(String monthKey) {
    final dt = DateTime.parse('$monthKey-01');
    return DateTime(dt.year, dt.month + 1, 0).day;
  }

  static String firstDayOfMonth(String monthKey) => '$monthKey-01';

  static String lastDayOfMonth(String monthKey) {
    final days = daysInMonth(monthKey);
    return '$monthKey-${days.toString().padLeft(2, '0')}';
  }

  static String previousMonthKey(String monthKey) {
    final dt = DateTime.parse('$monthKey-01');
    return toMonthKey(DateTime(dt.year, dt.month - 1, 1));
  }

  /// Monday of the week containing [date] (BR-05: week starts on Monday).
  static DateTime startOfWeek(DateTime date) {
    final clean = DateTime(date.year, date.month, date.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  /// Sunday of the week containing [date].
  static DateTime endOfWeek(DateTime date) =>
      startOfWeek(date).add(const Duration(days: 6));

  /// Days elapsed in [monthKey] as of [now].
  /// For past months returns full month length; for current month returns [now.day].
  static int daysElapsedInMonth(String monthKey, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final currentKey = toMonthKey(ref);
    final total = daysInMonth(monthKey);
    if (monthKey == currentKey) return ref.day.clamp(1, total);
    if (monthKey.compareTo(currentKey) < 0) return total;
    return 0;
  }

  /// Remaining days in [monthKey] including today.
  static int remainingDaysIncludingToday(String monthKey, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final currentKey = toMonthKey(ref);
    final total = daysInMonth(monthKey);
    if (monthKey == currentKey) return (total - ref.day + 1).clamp(1, total);
    if (monthKey.compareTo(currentKey) > 0) return total;
    return 0;
  }
}
