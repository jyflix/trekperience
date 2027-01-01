import 'dart:math' as math;

import '../../domain/dates.dart';
import '../../domain/models/trek.dart';
import 'sun_times.dart';
import 'weather.dart';

/// What a day at this time of year is usually like on [trek], worked out on
/// the phone. Used when there is no forecast, and always labelled as what it
/// is.
///
/// It starts from the trek's own typical night and moves it with the month, so
/// it stays honest about places a general formula would get wrong.
WeatherReport seasonalEstimate(Trek trek, DateTime now) {
  final climate = _Climate.of(trek);
  final lat = trek.high.lat, lng = trek.high.lng;
  final km = trek.high.altitudeM / 1000;

  WeatherDay dayFor(DateTime date) {
    final wet = climate.wetShare(date);
    final minC = trek.nightTempC + climate.warmth(date) - climate.warmthInSeason(trek);
    final maxC = minC + 10 - 5 * wet;
    final sun = SunTimes.at(lat, lng, date);
    return WeatherDay(
      date: date.dateOnly,
      kind: switch (wet) {
        >= .5 when maxC <= 2 => WeatherKind.snow,
        >= .5 => WeatherKind.rain,
        >= .22 => WeatherKind.partly,
        _ => WeatherKind.clear,
      },
      minC: _half(minC),
      maxC: _half(maxC),
      rainPct: (wet * 20).round() * 5,
      windKmh: (8 + 5 * km + (climate == _Climate.sahyadri && wet > .5 ? 12 : 0)).roundToDouble(),
      uv: _uv(lat, date, km, wet),
      sunrise: sun.sunrise,
      sunset: sun.sunset,
    );
  }

  // One typical day, repeated. See [WeatherReport].
  final typical = dayFor(now);
  final days = [
    for (var i = 0; i < 7; i++)
      () {
        final date = now.dateOnly.plusDays(i);
        final sun = SunTimes.at(lat, lng, date);
        return WeatherDay(
          date: date,
          kind: typical.kind,
          minC: typical.minC,
          maxC: typical.maxC,
          rainPct: typical.rainPct,
          windKmh: typical.windKmh,
          uv: typical.uv,
          sunrise: sun.sunrise,
          sunset: sun.sunset,
        );
      }(),
  ];

  return WeatherReport(
    now: days.first.at(now, humidity: (40 + 50 * climate.wetShare(now)).round()),
    days: days,
    source: WeatherSource.seasonal,
    fetchedAt: now,
  );
}

/// The coldest night to reckon with on [trek] in [month], in whole degrees and
/// rounded to the cold side. In season it is never warmer than what the trek
/// says of its own nights.
int coldestNight(Trek trek, int month) {
  final climate = _Climate.of(trek);
  final shift = trek.nightTempC - climate.warmthInSeason(trek);
  final coldest = [
    for (final day in [1, 15, 28]) shift + climate.warmth(DateTime(2027, month, day)),
    if (trek.isInSeason(month)) trek.nightTempC.toDouble(),
  ].reduce(math.min);
  return coldest.floor();
}

/// The share of days with rain or snow on [trek] in [month], 0 to 100.
int rainyDaysPct(Trek trek, int month) => (_Climate.of(trek).wet[month - 1] * 100).round();

double _half(double value) => (value * 2).round() / 2;

/// Midday ultraviolet under a mostly clear sky.
double _uv(double lat, DateTime date, double km, double wet) {
  final day = date.difference(DateTime(date.year)).inDays;
  final tilt = -23.44 * math.cos((day + 10) / 365.25 * 2 * math.pi);
  final up = math.cos((lat - tilt) * math.pi / 180).clamp(0.0, 1.0);
  final value = 12.5 * math.pow(up, 2.42) * (1 + .07 * km) * (1 - .5 * wet);
  return (value * 2).round() / 2;
}

/// Broad climates of India's trekking country. Both tables run January to
/// December and are rough on purpose.
enum _Climate {
  westHimalaya(
    swing: 8.5,
    warm: _hills,
    wet: [.25, .3, .3, .2, .25, .4, .75, .75, .4, .1, .06, .12],
  ),
  kashmir(swing: 11, warm: _hills, wet: [.35, .4, .45, .4, .35, .25, .35, .3, .2, .15, .12, .25]),
  ladakh(
    swing: 12.5,
    warm: _hills,
    wet: [.12, .12, .12, .1, .08, .08, .15, .15, .06, .04, .03, .08],
  ),
  eastHimalaya(
    swing: 5.5,
    warm: _hills,
    wet: [.1, .15, .3, .45, .6, .8, .88, .85, .7, .3, .08, .06],
  ),
  northEast(swing: 5.5, warm: _hills, wet: [.06, .12, .3, .55, .65, .8, .85, .8, .7, .4, .1, .05]),
  sahyadri(swing: 4, warm: _monsoon, wet: [0, 0, .01, .02, .08, .65, .95, .93, .6, .18, .05, .02]),
  southGhats(swing: 3, warm: _monsoon, wet: [.04, .05, .12, .3, .4, .85, .9, .8, .5, .5, .35, .12]),
  aravalli(
    swing: 8,
    warm: [-1, -.7, -.1, .5, .9, 1, .5, .3, .35, .2, -.35, -.85],
    wet: [.03, .03, .03, .02, .05, .2, .5, .5, .25, .05, .02, .02],
  ),
  islands(
    swing: 1.2,
    warm: [-.8, -.4, .3, 1, .6, 0, 0, 0, -.2, 0, 0, -.5],
    wet: [.1, .05, .06, .12, .6, .7, .72, .72, .68, .6, .45, .2],
  );

  const _Climate({required this.swing, required this.warm, required this.wet});

  /// Half the difference between the coldest month and the warmest, in °C.
  final double swing;

  /// Each month between -1, the coldest, and 1, the warmest.
  final List<double> warm;

  /// The share of days with rain or snow.
  final List<double> wet;

  static const _hills = [-1.0, -.85, -.45, 0.0, .45, .8, 1.0, .95, .65, .1, -.45, -.85];
  static const _monsoon = [-1.0, -.5, .25, .85, 1.0, .3, -.1, -.2, 0.0, .3, -.4, -.9];

  static _Climate of(Trek trek) => switch (trek.region) {
    TrekRegion.garhwal || TrekRegion.kumaon || TrekRegion.himachal => westHimalaya,
    TrekRegion.kashmir => kashmir,
    TrekRegion.ladakh => ladakh,
    TrekRegion.sikkimDarjeeling => eastHimalaya,
    TrekRegion.northeast => northEast,
    TrekRegion.sahyadri => sahyadri,
    TrekRegion.westernGhats => southGhats,
    TrekRegion.aravalli => aravalli,
    TrekRegion.islands => islands,
  };

  double wetShare(DateTime date) => _at(wet, date).clamp(0.0, 1.0);

  double warmth(DateTime date) => _at(warm, date) * swing;

  double warmthInSeason(Trek trek) {
    final months = trek.bestMonths;
    if (months.isEmpty) return 0;
    return months.fold(0.0, (sum, month) => sum + warm[month - 1]) / months.length * swing;
  }

  /// Reads a monthly table on a given day, as if each value were the middle of
  /// its month, so nothing jumps on the first.
  static double _at(List<double> table, DateTime date) {
    final position = date.month - 1 + (date.day - 15.5) / 30.4;
    final before = position.floor();
    final a = table[before % 12], b = table[(before + 1) % 12];
    return a + (b - a) * (position - before);
  }
}
