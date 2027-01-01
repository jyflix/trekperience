import '../../domain/domain.dart';
import 'dice.dart';

/// Names and heights the seeded texts fill in, so that they are right for
/// whichever trek they land on.
extension TrekPlaces on Trek {
  /// Whether the demo may show people out here, or a seat to book. On a closed
  /// or restricted trek it would look as if they were walking past the order.
  /// Trips from before it are fine.
  bool get isBeingWalked => !isClosed && access != Access.restricted;

  /// Where people stop on the first day out, or about halfway on a day walk.
  Waypoint get firstCamp {
    final ahead = waypoints.skip(1);
    if (days >= 2) {
      for (final waypoint in ahead) {
        if (_restful.contains(waypoint.kind)) return waypoint;
      }
    }
    return waypoints[waypoints.length ~/ 2];
  }

  /// The highest place people sleep.
  Waypoint get topCamp {
    var top = firstCamp;
    for (final waypoint in waypoints) {
      if (waypoint.kind == WaypointKind.camp && waypoint.altitudeM > top.altitudeM) top = waypoint;
    }
    return top;
  }

  static const _restful = {WaypointKind.camp, WaypointKind.lake, WaypointKind.meadow};

  /// Where people sleep on [day], counted from 1.
  int campAltitudeOn(int day) {
    for (final stage in itinerary) {
      if (stage.day == day) return stage.toM;
    }
    return firstCamp.altitudeM;
  }

  /// A day in its season, a little before the last one up to [latest].
  DateTime goodDayBefore(DateTime latest, Dice dice) {
    var day = latest;
    for (var tries = 0; tries < 366 && !isInSeason(day.month); tries++) {
      day = day.plusDays(-1);
    }
    final earlier = day.plusDays(-dice.between(0, 20));
    return isInSeason(earlier.month) ? earlier : day;
  }

  bool has(WaypointKind kind) => waypoints.any((waypoint) => waypoint.kind == kind);

  /// Whether [text] makes sense here. On a few walks the high point is the
  /// place they start from, and nobody "reaches" that.
  bool suits(String text) => !text.contains('{high}') || high.altitudeM - base.altitudeM >= 200;

  /// Fills {camp}, {top}, {high}, {base}, {trek} and {nights} in a sentence.
  String fill(String text) => text
      .replaceAll('{camp}', shortPlace(firstCamp.name))
      .replaceAll('{top}', shortPlace(topCamp.name))
      .replaceAll('{high}', shortPlace(high.name))
      .replaceAll('{base}', shortPlace(base.name))
      .replaceAll('{trek}', name)
      .replaceAll('{nights}', '${days - 1}');
}

/// "Gulaba" for "Gulaba, 14th bend". The catalogue is exact about places;
/// people are not.
String shortPlace(String name) => name.split(RegExp(r'\s*[,(]')).first;
