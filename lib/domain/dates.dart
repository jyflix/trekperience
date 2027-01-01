/// Counting in calendar days.
///
/// Batches, refunds and countdowns care about dates, not hours. Adding a
/// 24-hour [Duration] drifts wherever clocks change, so these go through the
/// calendar instead.
library;

/// Weeks in [days], a begun one left out. Wherever somebody reads how many
/// weeks they have, it is this.
int wholeWeeks(int days) => days <= 0 ? 0 : days ~/ 7;

extension CalendarDays on DateTime {
  DateTime get dateOnly => DateTime(year, month, day);

  DateTime plusDays(int days) => DateTime(year, month, day + days);

  /// Whole days from this date to [other]; negative when [other] is earlier.
  int daysUntil(DateTime other) => DateTime.utc(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime.utc(year, month, day)).inDays;

  bool isSameDay(DateTime other) => year == other.year && month == other.month && day == other.day;
}
