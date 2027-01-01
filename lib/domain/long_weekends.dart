/// Public holidays, and what becomes of them when they meet a weekend.
library;

import 'dates.dart';

/// A public holiday of one year.
class Holiday {
  const Holiday(this.name, this.month, this.day, {this.followsMoon = false});

  final String name;
  final int month;
  final int day;

  /// Kept when the new moon has been seen, so the day can still move by one.
  final bool followsMoon;
}

/// A day off that is not a weekend, on its date.
typedef DayOff = ({DateTime date, Holiday holiday});

/// How a day of a [Break] comes to be free.
enum FreeBy { weekend, holiday, leave }

/// Days in a row without work, around at least one public holiday.
class Break {
  const Break({required this.from, required this.to, required this.holidays, required this.leave});

  final DateTime from;
  final DateTime to;

  /// Every holiday in it, those on a weekend too.
  final List<DayOff> holidays;

  /// The working days to ask for.
  final List<DateTime> leave;

  int get length => from.daysUntil(to) + 1;

  /// "Republic Day", "Ram Navami and Mahavir Jayanti".
  String get name {
    final names = [for (final off in holidays) off.holiday.name];
    return names.length < 2
        ? names.join()
        : '${names.take(names.length - 1).join(', ')} and ${names.last}';
  }

  /// Days that cost no leave.
  int get gift => length - leave.length;

  List<DateTime> get days => [for (var i = 0; i < length; i++) from.plusDays(i)];

  FreeBy why(DateTime day) => leave.any(day.isSameDay)
      ? FreeBy.leave
      : holidays.any((off) => off.date.isSameDay(day))
      ? FreeBy.holiday
      : FreeBy.weekend;

  bool holds(DateTime first, DateTime last) => !first.isBefore(from) && !last.isAfter(to);

  /// Whether the two have a day in common.
  bool meets(Break other) => !to.isBefore(other.from) && !from.isAfter(other.to);
}

/// The long weekends after [today], in order of date: for every holiday on a
/// working day the stretch that gives the most days for no more than [leave]
/// days of leave. Leave that buys nothing but itself is not spent.
List<Break> longWeekends({
  required DateTime today,
  required List<DayOff> holidays,
  required int leave,
  bool worksSaturdays = false,
  int atLeast = 3,
}) {
  bool isWeekend(DateTime day) =>
      day.weekday == DateTime.sunday || (day.weekday == DateTime.saturday && !worksSaturdays);
  final off = {for (final day in holidays) day.date.dateOnly};
  bool isFree(DateTime day) => isWeekend(day) || off.contains(day);

  /// Every stretch with [holiday] in it that ends where leave would run out.
  Iterable<Break> around(DateTime holiday) sync* {
    for (var spentBefore = 0; spentBefore <= leave; spentBefore++) {
      final asked = <DateTime>[];
      var from = holiday, to = holiday;
      for (var day = holiday.plusDays(-1); ; day = day.plusDays(-1)) {
        if (!isFree(day)) {
          if (asked.length == spentBefore) break;
          asked.add(day);
        }
        from = day;
      }
      for (var day = holiday.plusDays(1); ; day = day.plusDays(1)) {
        if (!isFree(day)) {
          if (asked.length == leave) break;
          asked.add(day);
        }
        to = day;
      }
      // Leave at either end only adds itself.
      while (asked.any(from.isSameDay)) {
        asked.removeWhere(from.isSameDay);
        from = from.plusDays(1);
      }
      while (asked.any(to.isSameDay)) {
        asked.removeWhere(to.isSameDay);
        to = to.plusDays(-1);
      }
      yield Break(
        from: from,
        to: to,
        leave: asked..sort(),
        holidays: [
          for (final day in holidays)
            if (!day.date.isBefore(from) && !day.date.isAfter(to)) day,
        ],
      );
    }
  }

  final found = [
    for (final day in off)
      if (!isWeekend(day))
        ...around(day).where((one) => one.length >= atLeast && one.from.isAfter(today)),
  ]..sort(_better);
  final kept = <Break>[];
  for (final one in found) {
    if (!kept.any(one.meets)) kept.add(one);
  }
  return kept..sort((a, b) => a.from.compareTo(b.from));
}

/// More days for nothing first, then less leave, then sooner.
int _better(Break a, Break b) {
  final gift = b.gift - a.gift;
  if (gift != 0) return gift;
  final leave = a.leave.length - b.leave.length;
  return leave != 0 ? leave : a.from.compareTo(b.from);
}
