import 'dart:math' as math;

import '../../core/scenery/light.dart';
import '../../core/util/format.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/models/trek.dart';

/// A real day at a real place, told to the scenery.
///
/// The scenery always raises its sun at the same painted hour. In January the
/// sun reaches Uttarakhand past seven, in June well before six, so this
/// stretches the clock until the two agree: at the trek's own sunrise the
/// painted sun stands on the ridge.
///
/// Times are hours as doubles, 6.5 for half past six. They may run past 24 or
/// below 0 while a finger drags through midnight.
class SunClock {
  const SunClock(this.times);

  factory SunClock.of(Trek trek, DateTime day) =>
      SunClock(SunTimes.at(trek.high.lat, trek.high.lng, day));

  final SunTimes times;

  double get rise => hourOf(times.sunrise);
  double get set => hourOf(times.sunset);

  /// How long the painted day lasts, and when it begins.
  static final double _paintedDay = 12 / (Light.at(12).sunTravel - Light.at(0).sunTravel);
  static final double _paintedRise = -Light.at(0).sunTravel * _paintedDay;
  static final double _paintedSet = _paintedRise + _paintedDay;

  /// Within this many hours the time is called by its name.
  static const _near = .11;

  static double hourOf(DateTime time) => time.hour + time.minute / 60 + time.second / 3600;

  /// The hour to paint when a watch shows [clock].
  double painted(double clock) {
    final h = clock % 24;
    if (h < rise) return h / rise * _paintedRise;
    if (h < set) return _paintedRise + (h - rise) / (set - rise) * _paintedDay;
    return _paintedSet + (h - set) / (24 - set) * (24 - _paintedSet);
  }

  /// What a watch shows when the scene is painted at [hour].
  double clockAt(double hour) {
    final h = hour % 24;
    if (h < _paintedRise) return h / _paintedRise * rise;
    if (h < _paintedSet) return rise + (h - _paintedRise) / _paintedDay * (set - rise);
    return set + (h - _paintedSet) / (24 - _paintedSet) * (24 - set);
  }

  bool isDay(double clock) => clock % 24 >= rise && clock % 24 < set;

  /// Moves the time as if the sun (at night, the moon) were pushed along its
  /// path by [share] of the whole way across.
  double push(double clock, double share) {
    // A long push may cross from day into night, where the pace is another.
    var left = share;
    var at = clock;
    const step = .05;
    while (left != 0) {
      final part = left.abs() < step ? left : step * left.sign;
      at += part * (isDay(at) ? set - rise : 24 - set + rise);
      left = left.abs() < step ? 0 : left - part;
    }
    return at;
  }

  /// "5:40 am", or "Sunrise 7:05" when it is that time.
  String label(double clock) {
    final h = clock % 24;
    String bare(DateTime time) => Format.time(time).split(' ').first;
    if ((h - rise).abs() < _near) return 'Sunrise ${bare(times.sunrise)}';
    if ((h - set).abs() < _near) return 'Sunset ${bare(times.sunset)}';
    return Format.time(times.sunrise.copyWith(hour: 0, minute: (h * 60).round(), second: 0));
  }

  /// The next whole hour, sunrise or sunset after [clock]. For people who step
  /// through the day instead of dragging.
  double later(double clock) => _stops(clock).firstWhere((stop) => stop > clock + .02);

  /// The one before.
  double earlier(double clock) => _stops(clock).lastWhere((stop) => stop < clock - .02);

  List<double> _stops(double clock) {
    final midnight = (clock / 24).floor() * 24.0;
    return [
      for (final day in [midnight - 24, midnight, midnight + 24])
        for (final h in [for (var i = 0; i < 24; i++) i.toDouble(), rise, set]) day + h,
    ]..sort();
  }

  /// The same time of day as [to], on whichever side of [from] is closer.
  static double nearest(double to, double from) => from + (to - from + 12) % 24 - 12;

  /// Where a journey to [now] starts so that it begins at [clock] and runs
  /// forwards, the way time does. A wait of nearly a whole day is not worth
  /// showing, so then it turns back a little instead.
  static double before(double now, double clock) {
    final wait = (now - clock) % 24;
    return wait > 21 ? now + 24 - wait : now - wait;
  }

  /// How long showing that journey should take.
  static Duration journey(double hours) =>
      Duration(milliseconds: (700 + 110 * math.min(hours.abs(), 18)).round());
}
