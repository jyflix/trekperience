import 'dart:math' as math;

import '../../core/scenery/scene_spec.dart' show Air;
import '../../domain/dates.dart';
import '../../domain/json.dart';

enum WeatherKind {
  clear('Clear', Air.clear),
  partly('Partly cloudy', Air.cloud),
  cloudy('Cloudy', Air.cloud),
  fog('Fog', Air.mist),
  drizzle('Drizzle', Air.rain),
  rain('Rain', Air.rain),
  snow('Snow', Air.snow),
  thunder('Thunderstorms', Air.rain);

  const WeatherKind(this.label, this.air);

  final String label;

  /// What a diorama shows for it.
  final Air air;

  bool get isWet => switch (this) {
    drizzle || rain || snow || thunder => true,
    clear || partly || cloudy || fog => false,
  };

  /// From the WMO weather codes forecasts use.
  static WeatherKind fromCode(int code) => switch (code) {
    0 || 1 => clear,
    2 => partly,
    3 => cloudy,
    45 || 48 => fog,
    >= 51 && <= 57 => drizzle,
    >= 61 && <= 67 || >= 80 && <= 82 => rain,
    >= 71 && <= 77 || 85 || 86 => snow,
    >= 95 && <= 99 => thunder,
    _ => cloudy,
  };
}

enum WeatherSource {
  /// A forecast from Open-Meteo.
  live,

  /// What this month is usually like. Not a forecast.
  seasonal,
}

class WeatherNow {
  const WeatherNow({
    required this.kind,
    required this.tempC,
    required this.feelsC,
    required this.windKmh,
    required this.humidity,
    required this.isDay,
  });

  final WeatherKind kind;
  final double tempC;
  final double feelsC;
  final double windKmh;
  final int humidity;
  final bool isDay;

  Json toJson() => {
    'kind': kind.name,
    'tempC': tempC,
    'feelsC': feelsC,
    'windKmh': windKmh,
    'humidity': humidity,
    'isDay': isDay,
  };

  factory WeatherNow.fromJson(Json j) => WeatherNow(
    kind: enumNamed(WeatherKind.values, j['kind'], WeatherKind.cloudy),
    tempC: j.real('tempC'),
    feelsC: j.real('feelsC'),
    windKmh: j.real('windKmh'),
    humidity: j.whole('humidity'),
    isDay: j.flag('isDay', true),
  );
}

class WeatherDay {
  const WeatherDay({
    required this.date,
    required this.kind,
    required this.minC,
    required this.maxC,
    required this.rainPct,
    required this.windKmh,
    required this.uv,
    required this.sunrise,
    required this.sunset,
    this.gustKmh,
    this.rainMm,
    this.snowCm,
  });

  final DateTime date;
  final WeatherKind kind;
  final double minC;
  final double maxC;

  /// The chance of rain or snow. In a seasonal estimate, how many days in a
  /// hundred are wet at this time of year.
  final int rainPct;
  final double windKmh;
  final double uv;
  final DateTime sunrise;
  final DateTime sunset;

  /// Only a forecast knows these.
  final double? gustKmh;
  final double? rainMm;
  final double? snowCm;

  /// This day at the hour of [time], read off its range: coldest a little
  /// before sunrise, warmest at half past two.
  WeatherNow at(DateTime time, {int humidity = 50}) {
    final hour = time.hour + time.minute / 60;
    final warmth = (1 - math.cos((hour - 2.5) / 24 * 2 * math.pi)) / 2;
    final tempC = minC + (maxC - minC) * warmth;
    final minutes = time.hour * 60 + time.minute;
    return WeatherNow(
      kind: kind,
      tempC: tempC,
      feelsC: windChill(tempC, windKmh),
      windKmh: windKmh,
      humidity: humidity,
      isDay:
          minutes >= sunrise.hour * 60 + sunrise.minute &&
          minutes < sunset.hour * 60 + sunset.minute,
    );
  }

  Json toJson() => {
    'date': writeDate(date),
    'kind': kind.name,
    'minC': minC,
    'maxC': maxC,
    'rainPct': rainPct,
    'windKmh': windKmh,
    'uv': uv,
    'sunrise': writeInstant(sunrise),
    'sunset': writeInstant(sunset),
    'gustKmh': ?gustKmh,
    'rainMm': ?rainMm,
    'snowCm': ?snowCm,
  };

  factory WeatherDay.fromJson(Json j) => WeatherDay(
    date: j.date('date'),
    kind: enumNamed(WeatherKind.values, j['kind'], WeatherKind.cloudy),
    minC: j.real('minC'),
    maxC: j.real('maxC'),
    rainPct: j.whole('rainPct'),
    windKmh: j.real('windKmh'),
    uv: j.real('uv'),
    sunrise: j.instant('sunrise'),
    sunset: j.instant('sunset'),
    gustKmh: j.realOrNull('gustKmh'),
    rainMm: j.realOrNull('rainMm'),
    snowCm: j.realOrNull('snowCm'),
  );
}

/// The weather at a trek's high point. A seasonal estimate is for its high
/// camp instead, and every one of its days is the same typical day: inventing
/// differences between them would make a guess look like a forecast.
class WeatherReport {
  const WeatherReport({
    required this.now,
    required this.days,
    required this.source,
    required this.fetchedAt,
  });

  final WeatherNow now;

  /// Today first, never empty.
  final List<WeatherDay> days;
  final WeatherSource source;

  /// When it was asked for. A saved forecast keeps its own time.
  final DateTime fetchedAt;

  bool get isLive => source == WeatherSource.live;

  WeatherDay get today => days.first;

  /// Null when [date] is beyond what is known.
  WeatherDay? dayOn(DateTime date) {
    for (final day in days) {
      if (day.date.isSameDay(date)) return day;
    }
    return null;
  }

  /// The day to show somebody who asks at [now]. After midnight that is no
  /// longer the first one, until a new report has come in.
  WeatherDay currentDay(DateTime now) => dayOn(now) ?? today;

  Json toJson() => {
    'now': now.toJson(),
    'days': [for (final day in days) day.toJson()],
    'source': source.name,
    'fetchedAt': writeInstant(fetchedAt),
  };

  factory WeatherReport.fromJson(Json j) => WeatherReport(
    now: WeatherNow.fromJson(j['now']! as Json),
    days: j.objects('days', WeatherDay.fromJson),
    source: enumNamed(WeatherSource.values, j['source'], WeatherSource.seasonal),
    fetchedAt: j.instant('fetchedAt'),
  );
}

/// A temperature moved to another height: about 6 °C for every 1,000 m.
///
/// A rule of thumb, so say "about" when showing it. On still winter nights the
/// valley can be colder than the slope.
double tempAtHeight(double tempC, {required int fromM, required int toM}) =>
    tempC + (fromM - toM) * 6 / 1000;

/// What cold air feels like in the wind, by the formula weather services use.
/// Outside its range the air feels like what it is.
double windChill(double tempC, double windKmh) {
  if (tempC > 10 || windKmh < 4.8) return tempC;
  final v = math.pow(windKmh, .16);
  return 13.12 + .6215 * tempC - 11.37 * v + .3965 * tempC * v;
}
