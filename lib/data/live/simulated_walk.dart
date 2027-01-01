import 'dart:math' as math;

import '../../domain/models/trek.dart';
import '../../domain/walking_time.dart';

/// Where a simulated walker is at one moment.
class WalkMoment {
  const WalkMoment({
    required this.km,
    required this.day,
    required this.hour,
    required this.onFoot,
    required this.isNight,
    required this.isOver,
  });

  final double km;

  /// Day of the trek, from 1.
  final int day;

  /// Time of day, 0 to 24, for the light.
  final double hour;

  /// Time spent walking so far, as it would be on the real trek.
  final Duration onFoot;

  /// Asleep in camp while the night goes by.
  final bool isNight;
  final bool isOver;
}

/// A whole trek in about a minute: the days and nights of its itinerary,
/// played along its route. For trying the trail screens from a sofa.
class SimulatedWalk {
  SimulatedWalk(this.trek) {
    // Camps are where the itinerary's days end. Days that fall beyond the
    // drawn route are its way back, which is not drawn.
    final camps = <double>[];
    var km = 0.0;
    for (final day in trek.itinerary) {
      km += day.km;
      if (day.km > 0 && km < trek.routeKm - .5) camps.add(km);
    }
    final ends = [...camps, trek.routeKm];

    final nights = camps.length * _night;
    final total = math.min(_longest, _shortest + camps.length * 8);
    final walking = total - nights;
    final whole = math.max(1, trek.walkingTime(0, trek.routeKm).inSeconds);

    var from = 0.0, t = 0.0;
    for (final (i, to) in ends.indexed) {
      final seconds = trek.walkingTime(from, to).inSeconds / whole * walking;
      _legs.add(
        _Leg(day: i + 1, start: t, end: t + seconds, fromKm: from, toKm: to, isNight: false),
      );
      t += seconds;
      if (i < ends.length - 1) {
        _legs.add(_Leg(day: i + 1, start: t, end: t + _night, fromKm: to, toKm: to, isNight: true));
        t += _night;
      }
      from = to;
    }
    length = Duration(milliseconds: (t * 1000).round());
  }

  static const _shortest = 40.0, _longest = 90.0, _night = 2.4;
  static const _dawn = setsOutAt, _dusk = 17.6;

  /// The hour of the day it begins.
  static const setsOutAt = 6.3;

  final Trek trek;
  final _legs = <_Leg>[];

  /// How long the whole show takes.
  late final Duration length;

  WalkMoment at(Duration time) {
    final t = time.inMilliseconds / 1000;
    final isOver = time >= length;
    final leg = _legs.firstWhere((leg) => t < leg.end, orElse: () => _legs.last);
    final part = leg.end <= leg.start
        ? 1.0
        : ((t - leg.start) / (leg.end - leg.start)).clamp(0.0, 1.0);
    final km = leg.fromKm + (leg.toKm - leg.fromKm) * part;
    return WalkMoment(
      km: km,
      day: leg.day,
      hour: leg.isNight
          ? (_dusk + (24 - _dusk + _dawn) * part) % 24
          : _dawn + (_dusk - _dawn) * part,
      onFoot: trek.walkingTime(0, km),
      isNight: leg.isNight,
      isOver: isOver,
    );
  }
}

class _Leg {
  const _Leg({
    required this.day,
    required this.start,
    required this.end,
    required this.fromKm,
    required this.toKm,
    required this.isNight,
  });

  final int day;

  /// Seconds into the show.
  final double start;
  final double end;
  final double fromKm;
  final double toKm;
  final bool isNight;
}
