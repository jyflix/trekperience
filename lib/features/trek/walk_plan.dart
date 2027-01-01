import 'dart:math' as math;

import '../../domain/models/trek.dart';
import '../../domain/walking_time.dart';

/// A day of a trek, laid on its route.
class WalkDay {
  const WalkDay({
    required this.plan,
    required this.fromKm,
    required this.toKm,
    required this.topM,
    required this.lowM,
    required this.endM,
    required this.isLast,
    this.bed,
    this.gainM = 0,
  });

  final TrekDay plan;

  /// Where on the walk the day begins and ends. The same on a day of rest or
  /// on the road.
  final double fromKm;
  final double toKm;

  /// The highest point of the day. An itinerary says where a day starts and
  /// ends, which hides a summit reached in between.
  final int topM;

  /// The lowest point of the day.
  final int lowM;

  /// Where the walking stops. Lower than the itinerary's own end on a walk up
  /// and back, which names the top.
  final int endM;
  final bool isLast;

  /// The name of the place where the night is spent, when the route knows it.
  final String? bed;

  /// How much higher the night is than the one before.
  final int gainM;

  bool get isOnFoot => plan.km > 0;

  /// Whether the day goes well above both its ends.
  bool get goesOver => topM > math.max(plan.fromM, endM) + 30;

  /// Whether the day goes well below both its ends, as on a walk down into a
  /// gorge and back.
  bool get goesUnder => lowM < math.min(plan.fromM, endM) - 30;

  /// Whether the night breaks the rule in `Safety.acclimatise`: above 3,000 m,
  /// no more than 500 m higher than the night before.
  bool get isBigJump => !isLast && plan.toM > 3000 && gainM > 500;
}

/// The whole walk from the first step to the last, whatever shape the trek's
/// route was written down in.
///
/// Most routes follow the walk to its end, and name little on the way back.
/// Where that is as long as the way out it is the same path, so the places on
/// it are met again. Some routes stop at the high point; then the way back is
/// drawn from camp to camp, as far as the itinerary knows it.
class WalkPlan {
  WalkPlan._({required this._walk, required this.days});

  factory WalkPlan.of(Trek trek) {
    final told = trek.itinerary.fold(0.0, (sum, day) => sum + day.km);
    final stopsShort = trek.routeKm > 0 && told > trek.routeKm * 1.5;
    final km = stopsShort ? told : trek.routeKm;
    final scale = told > 0 ? km / told : 0.0;

    var walked = 0.0;
    final ends = [for (final day in trek.itinerary) math.min(km, (walked += day.km) * scale)];

    final stops = _metAgain([
      for (final w in trek.waypoints) w.as(name: _bare(w.name)),
      if (stopsShort)
        for (final (i, day) in trek.itinerary.indexed)
          if (ends[i] > trek.routeKm) _endOf(day, trek.waypoints).as(km: ends[i]),
    ]);
    final walk = trek.copyWith(
      waypoints: stops,
      distanceKm: km,
      // Hours on the road would make the whole walk look slower than it is.
      itinerary: [
        for (final day in trek.itinerary)
          if (day.km > 0) day,
      ],
    );

    return WalkPlan._(
      walk: walk,
      days: [
        for (final (i, day) in trek.itinerary.indexed)
          () {
            final from = i == 0 ? 0.0 : ends[i - 1], to = ends[i];
            final end = day.km > 0 && stops.isNotEmpty ? walk.altitudeAt(to).round() : day.toM;
            // Heights in an itinerary are rounded differently from those of a
            // route; only a real drop means the day came back down.
            final endM = end < day.toM - 60 ? end : day.toM;
            final heights = [
              day.fromM,
              day.toM,
              if (day.km > 0)
                for (final stop in stops)
                  if (stop.km > from && stop.km < to) stop.altitudeM,
            ];
            return WalkDay(
              plan: day,
              fromKm: from,
              toKm: to,
              topM: heights.reduce(math.max),
              lowM: heights.reduce(math.min),
              endM: endM,
              isLast: i == trek.itinerary.length - 1,
              bed: _placeAt(stops, to, endM, km),
              gainM:
                  day.toM -
                  (i > 0
                      ? trek.itinerary[i - 1].toM
                      : day.km > 0
                      ? day.fromM
                      : day.toM),
            );
          }(),
      ],
    );
  }

  /// The trek with its route completed, and only the days on foot.
  final Trek _walk;
  final List<WalkDay> days;

  /// Whether there is enough to draw a climb and tell its days.
  bool get isDrawable => days.isNotEmpty && stops.length > 1 && km > 0;

  /// Every place along the way, there and back.
  List<Waypoint> get stops => _walk.waypoints;

  /// Length of the walk.
  double get km => _walk.routeKm;

  /// Metres climbed from the first step to the last.
  int get climbM => _walk.ascentM;

  /// Height of the trail after [walked] kilometres.
  double altitudeAt(double walked) => _walk.altitudeAt(walked);

  /// About how long it takes from one point of the walk to another.
  Duration timeBetween(double fromKm, double toKm) => _walk.walkingTime(fromKm, toKm);

  Duration get hoursOnFoot => _walk.hoursOnFoot;

  /// The highest place.
  late final Waypoint? top = stops.isEmpty
      ? null
      : stops.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a);

  /// The day someone is on after [walked] kilometres, as an index.
  int dayAt(double walked) {
    for (final (i, day) in days.indexed) {
      if (day.isOnFoot && walked <= day.toKm) return i;
    }
    return math.max(0, days.length - 1);
  }

  /// "Brahmatal camp (return)" is still Brahmatal camp.
  static String _bare(String name) => name.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();

  /// Where [day] ends, among the [places] of the way out. Two of them can lie
  /// at one height, and then the title of the day knows which.
  static Waypoint _endOf(TrekDay day, List<Waypoint> places) {
    final close = [
      for (final place in places)
        if ((place.altitudeM - day.toM).abs() <= 15) place.as(name: _bare(place.name)),
    ];
    return close.where((place) => day.title.endsWith(place.name)).firstOrNull ??
        close.firstOrNull ??
        Waypoint(name: '', km: 0, altitudeM: day.toM, kind: WaypointKind.camp);
  }

  /// Fills in the places that are passed a second time.
  static List<Waypoint> _metAgain(List<Waypoint> told) {
    final stops = <Waypoint>[];
    for (final next in told) {
      if (stops.isNotEmpty) stops.addAll(_between(stops, next));
      stops.add(next);
    }
    return stops;
  }

  /// The places between the last of [stops] and [next], when the walk goes back
  /// there by the path it came on.
  static List<Waypoint> _between(List<Waypoint> stops, Waypoint next) {
    final here = stops.last;
    final there = stops.lastIndexWhere((stop) => stop.isSamePlace(next));
    final came = stops.indexWhere((stop) => stop.isSamePlace(here), there + 1);
    if (there < 0 || came < there + 2) return const [];
    final out = stops[came].km - stops[there].km, back = next.km - here.km;
    final off = (back - out).abs() / out;
    final again = [
      for (final stop in stops.sublist(there + 1, came).reversed)
        stop.as(km: here.km + (stops[came].km - stop.km) / out * back),
    ];
    // Another path can be nearly as long, but then it keeps to other heights.
    bool fits(Waypoint stop) {
      final straight =
          here.altitudeM + (next.altitudeM - here.altitudeM) * (stop.km - here.km) / back;
      return (stop.altitudeM - straight).abs() <= 250;
    }

    return off <= .03 || off <= .15 && again.every(fits) ? again : const [];
  }

  /// The place near [at] whose height is the one the itinerary gives.
  static String? _placeAt(List<Waypoint> stops, double at, int altitudeM, double km) {
    final reach = math.max(1.0, km * .06);
    Waypoint? best;
    for (final stop in stops) {
      if ((stop.altitudeM - altitudeM).abs() > 40 || (stop.km - at).abs() > reach) continue;
      if (best == null || (stop.km - at).abs() < (best.km - at).abs()) best = stop;
    }
    return best == null || best.name.isEmpty ? null : best.name;
  }
}

extension Place on Waypoint {
  Waypoint as({String? name, double? km}) =>
      Waypoint(name: name ?? this.name, km: km ?? this.km, altitudeM: altitudeM, kind: kind);

  /// Whether both are the same spot, under a longer or a shorter name.
  bool isSamePlace(Waypoint other) {
    if ((altitudeM - other.altitudeM).abs() > 15) return false;
    Set<String> words(String name) => name.toLowerCase().split(RegExp('[^a-z0-9]+')).toSet();
    final a = words(name), b = words(other.name);
    return a.length < b.length ? b.containsAll(a) : a.containsAll(b);
  }
}
