import 'dart:math' as math;

import '../../core/util/format.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';

/// A place on one day's walk, measured from that morning's camp.
typedef DayPoint = ({double km, int altitudeM, String name, WaypointKind? kind});

/// One day of a trek the way its leader needs it: from this morning's camp to
/// tonight's, what lies between, and when the group should be where.
///
/// The catalogue keeps a trek's days and its route apart, and some routes stop
/// at the high point. So the two ends come from the itinerary, and only the
/// places in between from the route.
class TrailDay {
  TrailDay._(this.trek, this.plan, this.points)
    : _hill = trek.copyWith(
        waypoints: [
          for (final point in points)
            Waypoint(
              name: point.name,
              km: point.km,
              altitudeM: point.altitudeM,
              kind: point.kind ?? WaypointKind.viewpoint,
            ),
        ],
      );

  /// Day [number] of [trek], from 1. Null when its itinerary has no such day.
  static TrailDay? of(Trek trek, int number) {
    if (number < 1 || number > trek.itinerary.length) return null;
    final plan = trek.itinerary[number - 1];
    final startKm = _walkedBefore(trek, number);
    final endKm = startKm + plan.km;

    final last = _near(trek, endKm, plan.km > 0 ? null : plan.toM);
    final first = _near(trek, startKm, plan.fromM);
    final startsAt = first?.name ?? _endOf(trek, number - 1) ?? _startInTitle(plan.title) ?? 'camp';
    final endsAt =
        last?.name ??
        _endInTitle(plan.title) ??
        (plan.toM == plan.fromM ? startsAt : null) ??
        'camp';
    return TrailDay._(trek, plan, [
      if (plan.km > 0) ...[
        (km: 0, altitudeM: first?.altitudeM ?? plan.fromM, name: startsAt, kind: first?.kind),
        for (final place in trek.waypoints)
          if (place.km > startKm + _sameSpotKm && place.km < endKm - _sameSpotKm)
            (
              km: place.km - startKm,
              altitudeM: place.altitudeM,
              name: _plain(place.name),
              kind: place.kind,
            ),
      ],
      (km: plan.km, altitudeM: last?.altitudeM ?? plan.toM, name: endsAt, kind: last?.kind),
    ]);
  }

  /// The whole trek as one long day, for a look at what is coming.
  factory TrailDay.whole(Trek trek) => TrailDay._(
    trek,
    TrekDay(
      day: 0,
      title: trek.name,
      km: trek.routeKm,
      hours: trek.itinerary.fold(0, (sum, day) => sum + (day.km > 0 ? day.hours : 0)),
      fromM: trek.waypoints.first.altitudeM,
      toM: trek.waypoints.last.altitudeM,
    ),
    [
      for (final place in trek.waypoints)
        (km: place.km, altitudeM: place.altitudeM, name: _plain(place.name), kind: place.kind),
    ],
  );

  final Trek trek;
  final TrekDay plan;

  /// In walking order. A day without walking has one: where they are.
  final List<DayPoint> points;

  /// The same trek with only this day's line in it, for its smooth heights.
  final Trek _hill;

  /// Waypoints this close to the end of a day are the end of the day.
  static const _sameSpotKm = .3;

  /// Close enough to call two heights the same, in metres.
  static const _sameHeightM = 40;
  static const _steps = 60;

  int get number => plan.day;
  double get km => plan.km;

  /// False on days of driving or rest.
  bool get walks => plan.km > 0;

  DayPoint get start => points.first;
  DayPoint get end => points.last;

  DayPoint get top => points.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a);

  /// The place the day is about, when it lies on the way: the top or the pass,
  /// or where a walk there and back turns. Null on a day from one camp to the
  /// next that only goes up, or only down.
  DayPoint? get goal {
    if (top != start && top != end) return top;
    if (points.length < 3 || start.name != end.name) return null;
    return points.reduce((a, b) => (b.km - km / 2).abs() < (a.km - km / 2).abs() ? b : a);
  }

  /// The last day of the trek.
  bool get isLast => number >= trek.itinerary.length;

  int get climbM => _sum((change) => math.max(0, change));
  int get dropM => _sum((change) => math.max(0, -change));

  /// What the itinerary allows for the walk, rests included. An estimate.
  Duration get onFoot => walks ? Duration(minutes: (plan.hours * 60).round()) : Duration.zero;

  double altitudeAt(double km) => _hill.altitudeAt(km);

  /// Time on foot from camp to [km].
  Duration timeTo(double km) {
    if (!walks) return Duration.zero;
    final at = (km / this.km).clamp(0.0, 1.0) * _steps;
    final i = math.min(at.floor(), _steps - 1);
    final share = _clock[i] + (_clock[i + 1] - _clock[i]) * (at - i);
    return onFoot * share;
  }

  /// Distance from camp after [walked] on foot.
  double kmAfter(Duration walked) {
    if (!walks || walked <= Duration.zero) return 0;
    if (walked >= onFoot) return km;
    final share = walked.inSeconds / onFoot.inSeconds;
    var i = 0;
    while (_clock[i + 1] < share) {
      i++;
    }
    return (i + (share - _clock[i]) / (_clock[i + 1] - _clock[i])) / _steps * km;
  }

  /// Where on the day's walk [altitudeM] is reached, nearest to [about] when
  /// the way passes that height more than once. Null when it never does.
  double? kmAt(int altitudeM, {required double about}) {
    if (!walks) return null;
    double? best;
    for (var i = 0; i <= _steps * 2; i++) {
      final km = this.km * i / (_steps * 2);
      final off = (altitudeAt(km) - altitudeM).abs();
      if (off > _sameHeightM) continue;
      if (best == null || (km - about).abs() < (best - about).abs()) best = km;
    }
    return best;
  }

  /// The first place still ahead of someone [km] from camp.
  DayPoint? after(double km) {
    for (final point in points) {
      if (point.km > km + .05) return point;
    }
    return null;
  }

  /// The share of the day's time spent up to each of [_steps] even stretches.
  ///
  /// Naismith's rule says which parts are slow, the itinerary how long the
  /// whole day takes. That way a steep hour counts as an hour.
  late final List<double> _clock = () {
    final spent = [0.0];
    var height = altitudeAt(0);
    for (var i = 1; i <= _steps; i++) {
      final next = altitudeAt(km * i / _steps);
      spent.add(spent.last + km / _steps / 5 + math.max(0, next - height) / 600);
      height = next;
    }
    return [for (final hours in spent) hours / spent.last];
  }();

  int _sum(int Function(int change) part) {
    var total = 0;
    for (var i = 1; i < points.length; i++) {
      total += part(points[i].altitudeM - points[i - 1].altitudeM);
    }
    return total;
  }

  static double _walkedBefore(Trek trek, int number) =>
      trek.itinerary.take(number - 1).fold(0, (sum, day) => sum + day.km);

  /// The waypoint at [km]. Given a [height], only one that agrees with it: a
  /// drive can end far from the trailhead.
  static Waypoint? _near(Trek trek, double km, int? height) {
    for (final place in trek.waypoints) {
      if ((place.km - km).abs() <= _sameSpotKm &&
          (height == null || (place.altitudeM - height).abs() <= _sameHeightM)) {
        return Waypoint(
          name: _plain(place.name),
          km: place.km,
          altitudeM: place.altitudeM,
          kind: place.kind,
        );
      }
    }
    return null;
  }

  static String? _endOf(Trek trek, int number) => number < 1 ? null : of(trek, number)?.end.name;

  /// "Brahmatal camp (return)" is still Brahmatal camp.
  static String _plain(String name) => name.replaceAll(RegExp(r'\s*\([^)]*\)$'), '');

  static String? _startInTitle(String title) =>
      RegExp(r'^(?:Drive )?(.+?) to ').firstMatch(title)?.group(1);

  /// "Summit, then down to Hargaon" ends at Hargaon, "Rest day at Kara" at
  /// Kara. A day that goes somewhere "and back" does not say where.
  static String? _endInTitle(String title) => title.endsWith('and back')
      ? null
      : RegExp(r'^.*\b(?:to|at|in) (.+)$')
            .firstMatch(title)
            ?.group(1)
            ?.split(RegExp(',| over | by road'))
            .first;
}

/// When a day happens: what the leader told the group if there is a briefing,
/// and otherwise a guess that has to be shown as one.
class DayTimes {
  /// [readings] are the health checks of that day. Each says how high the group
  /// was at a certain time, which beats any plan.
  factory DayTimes(
    TrailDay day, {
    required DateTime start,
    bool briefed = false,
    DateTime? turnBy,
    Iterable<HealthReading> readings = const [],
  }) {
    final planned = start.add(day.onFoot);
    HealthReading? seen;
    var from = start;
    for (final reading in readings) {
      if (seen != null && !reading.at.isAfter(seen.at)) continue;
      final km = day.kmAt(reading.altitudeM, about: day.kmAfter(reading.at.difference(start)));
      // Still at the camp they woke up in.
      if (km == null || km < .3) continue;
      // In tonight's camp they may have been for hours.
      if (km > day.km - .3 && reading.at.isAfter(planned)) continue;
      seen = reading;
      from = reading.at.subtract(day.timeTo(km));
    }
    return DayTimes._(
      day,
      start: seen != null && seen.at.isBefore(start) ? seen.at : start,
      from: from,
      turnBy: turnBy,
      briefed: briefed,
      seen: seen,
    );
  }

  const DayTimes._(
    this._day, {
    required this.start,
    required this._from,
    required this.turnBy,
    required this.briefed,
    required this.seen,
  });

  final TrailDay _day;
  final DateTime start;

  /// When they would have had to leave, at the itinerary's pace, to be where
  /// they were [seen].
  final DateTime _from;
  final DateTime? turnBy;

  /// Whether [start] comes from the leader's own briefing.
  final bool briefed;

  /// The latest check on the way, if the times go by it.
  final HealthReading? seen;

  DateTime get arrival => at(_day.km);

  /// When they should be [km] from this morning's camp.
  DateTime at(double km) => _from.add(_day.timeTo(km));

  double kmBy(DateTime time) => _day.kmAfter(time.difference(_from));

  /// [at] to the nearest five minutes: an estimate should look like one.
  String about(double km) {
    final time = at(km);
    final minutes = (time.minute / 5).round() * 5;
    return Format.time(DateTime(time.year, time.month, time.day, time.hour, minutes));
  }

  /// What these times rest on, in one line.
  String get basis {
    if (seen case final check?) {
      return 'Estimated from your ${Format.time(check.at)} check at '
          '${metres(check.altitudeM)}.';
    }
    final begins = Format.time(start);
    return briefed
        ? 'Estimated from your briefing: $begins start.'
        : 'Estimated for a $begins start.';
  }
}

enum WalkPhase { before, walking, arrived }

/// Where the group should be at a moment of the day, by the itinerary.
class Whereabouts {
  factory Whereabouts.at(DateTime now, TrailDay day, DayTimes times) {
    final phase = now.isBefore(times.start)
        ? WalkPhase.before
        : now.isBefore(times.arrival)
        ? WalkPhase.walking
        : WalkPhase.arrived;
    final km = switch (phase) {
      WalkPhase.before => 0.0,
      WalkPhase.walking => times.kmBy(now),
      WalkPhase.arrived => day.km,
    };
    return Whereabouts._(
      phase: phase,
      km: km,
      altitudeM: day.altitudeAt(km).round(),
      next: day.after(km),
    );
  }

  const Whereabouts._({
    required this.phase,
    required this.km,
    required this.altitudeM,
    required this.next,
  });

  final WalkPhase phase;

  /// From this morning's camp.
  final double km;
  final int altitudeM;

  /// The next named place. Null once they are there.
  final DayPoint? next;
}

/// [date] at a written time such as "06:30".
DateTime clockOn(DateTime date, String time) {
  final parts = time.split(':').map(int.tryParse).toList();
  return DateTime(
    date.year,
    date.month,
    date.day,
    parts.first ?? 0,
    parts.length > 1 ? parts[1] ?? 0 : 0,
  );
}

/// "9:00 am", when a batch meets on its first morning.
String reportTime(Batch batch) => Format.time(clockOn(batch.start, batch.reportAt));
