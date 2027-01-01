import 'dart:math';

import '../../domain/dates.dart';

/// Times in the demo world, counted from the moment it is made.
class Moments {
  const Moments(this.now);

  final DateTime now;

  DateTime get today => now.dateOnly;

  DateTime ago({int days = 0, int hours = 0, int minutes = 0}) =>
      now.subtract(Duration(days: days, hours: hours, minutes: minutes));

  /// [hour]:[minute] some days ago, and never later than now.
  ///
  /// The world has to hold together at one in the morning as well. What should
  /// have happened at seven today is then squeezed into the time since
  /// midnight, still in the right order.
  DateTime at(int daysAgo, int hour, [int minute = 0]) {
    final time = DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
    if (daysAgo > 0) return time;
    final minutesToday = now.hour * 60 + now.minute;
    final slack = min(12, minutesToday / 2) * (1 - (hour * 60 + minute) / 1440);
    final latest = now.subtract(Duration(seconds: (slack * 60).round()));
    return time.isBefore(latest) ? time : latest;
  }
}
