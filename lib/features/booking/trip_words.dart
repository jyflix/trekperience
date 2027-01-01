import 'package:intl/intl.dart' show DateFormat;

import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// "Gulaba" for "Gulaba, 14th bend". The catalogue is exact about places; a
/// ticket has room for the name people say.
String shortPlaceName(String name) => name.split(RegExp(r'\s*[,(]')).first;

/// Where a walk is headed: nearly always its highest point. The few walks that
/// start from their highest point go down to something worth seeing, so there
/// it is the far end.
Waypoint destinationOf(Trek trek) {
  final high = trek.high;
  final atStart = high.altitudeM - trek.base.altitudeM < 20;
  if (atStart) {
    for (final stop in trek.waypoints.reversed) {
      if (stop.km > 0 && !stop.name.contains('(return)')) return stop;
    }
  }
  for (final stop in trek.waypoints) {
    if (stop.altitudeM == high.altitudeM) {
      return Waypoint(name: high.name, km: stop.km, altitudeM: high.altitudeM, kind: stop.kind);
    }
  }
  return Waypoint(
    name: high.name,
    km: trek.routeKm / 2,
    altitudeM: high.altitudeM,
    kind: WaypointKind.summit,
  );
}

extension BatchWords on Batch {
  /// "6:30 am". Stored as "06:30", so that it never depends on a time zone.
  String get reportTime {
    final parts = reportAt.split(':');
    final hour = int.tryParse(parts.first), minute = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (hour == null || minute == null) return reportAt;
    return Format.time(DateTime(start.year, start.month, start.day, hour, minute));
  }

  /// "15–19 Jan"
  String get dates => Format.range(start, end);

  /// "Fri to Tue", or "Saturday" for a walk of one day.
  String get weekdays => days == 1
      ? DateFormat('EEEE').format(start)
      : '${DateFormat('EEE').format(start)} to ${DateFormat('EEE').format(end)}';
}

/// "Fri to Tue, 3 weekdays". People plan around the days they have to take off.
String spanWords(Batch batch) {
  final workdays = [
    for (var i = 0; i < batch.days; i++)
      if (batch.start.plusDays(i).weekday < DateTime.saturday) i,
  ].length;
  if (batch.days == 1) return batch.weekdays;
  return workdays == 0
      ? '${batch.weekdays}, a weekend'
      : '${batch.weekdays}, ${Format.plural(workdays, 'weekday', 'weekdays')}';
}

/// "today", "tomorrow", "in 6 days", "3 days ago".
String whenWords(int days) => switch (days) {
  0 => 'today',
  1 => 'tomorrow',
  > 1 => 'in $days days',
  -1 => 'yesterday',
  _ => '${-days} days ago',
};

/// "Ananya", "Ananya and Tejas", "Ananya, Tejas and 2 more".
String namesOf(Iterable<String> names, {int show = 2}) {
  final all = names.toList();
  if (all.length <= 1) return all.join();
  if (all.length == 2 && show >= 2) return '${all.first} and ${all.last}';
  final rest = all.length - show;
  if (rest > 0) return '${all.take(show).join(', ')} and $rest more';
  return '${all.take(all.length - 1).join(', ')} and ${all.last}';
}

/// A way to pay in the middle of a sentence: "by UPI", "by card".
String payWayWords(String way) => way == 'UPI' ? way : way.toLowerCase();

/// The first of a full name, for lists of people who know each other.
String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

/// The people in the demo world have numbers that cannot ring. Say so, rather
/// than let someone count on one.
bool isSampleNumber(String phone) => phone.replaceAll(' ', '').startsWith('+9100000');

extension RoleWords on Role {
  /// "an organiser", "a trek leader"
  String get withArticle {
    final noun = label.toLowerCase();
    return '${'aeiou'.contains(noun[0]) ? 'an' : 'a'} $noun';
  }
}
