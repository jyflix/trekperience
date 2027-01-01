import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/weather/open_meteo.dart';
import 'package:trekperience/data/weather/seasonal.dart';
import 'package:trekperience/data/weather/sun_times.dart';
import 'package:trekperience/data/weather/trek_window.dart';
import 'package:trekperience/data/weather/weather.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';

/// Shaped like a real answer, with a null in the last day.
Map<String, Object?> _answer({int days = 7, int code = 0}) => {
  'latitude': 30.1,
  'longitude': 79.6,
  'elevation': 3470,
  'utc_offset_seconds': 19800,
  'timezone': 'Asia/Kolkata',
  'current': {
    'time': '2027-01-09T07:30',
    'interval': 900,
    'temperature_2m': -9.4,
    'apparent_temperature': -14.8,
    'relative_humidity_2m': 41,
    'is_day': 1,
    'weather_code': code,
    'wind_speed_10m': 11.2,
  },
  'daily': {
    'time': [for (var i = 0; i < days; i++) '2027-01-${(9 + i).toString().padLeft(2, '0')}'],
    'weather_code': [for (var i = 0; i < days; i++) i == 2 ? 73 : code],
    'temperature_2m_max': [for (var i = 0; i < days; i++) -1.5 + i],
    'temperature_2m_min': [for (var i = 0; i < days; i++) i == 6 ? null : -11.0 + i],
    'precipitation_probability_max': [for (var i = 0; i < days; i++) i * 10],
    'precipitation_sum': [for (var i = 0; i < days; i++) 0.0],
    'snowfall_sum': [for (var i = 0; i < days; i++) i == 2 ? 6.3 : 0.0],
    'wind_speed_10m_max': [for (var i = 0; i < days; i++) 18.0],
    'wind_gusts_10m_max': [for (var i = 0; i < days; i++) 31.0],
    'uv_index_max': [for (var i = 0; i < days; i++) 4.2],
    'sunrise': [
      for (var i = 0; i < days; i++) '2027-01-${(9 + i).toString().padLeft(2, '0')}T07:02',
    ],
    'sunset': [
      for (var i = 0; i < days; i++) '2027-01-${(9 + i).toString().padLeft(2, '0')}T17:33',
    ],
  },
};

Matcher _around(DateTime time, {int minutes = 3}) => predicate<DateTime>(
  (actual) => actual.difference(time).inSeconds.abs() <= minutes * 60,
  'within $minutes min of $time',
);

final _winter = DateTime(2027, 1, 9, 7, 40);
final _trek = catalogTreks.firstWhere((trek) => trek.region == TrekRegion.garhwal);

WeatherDay _day({
  DateTime? date,
  WeatherKind kind = WeatherKind.clear,
  double minC = 2,
  double maxC = 12,
  double wind = 10,
  double? gusts,
  double? rain,
  double? snow,
}) => WeatherDay(
  date: date ?? DateTime(2027, 1, 9),
  kind: kind,
  minC: minC,
  maxC: maxC,
  rainPct: 0,
  windKmh: wind,
  gustKmh: gusts,
  rainMm: rain,
  snowCm: snow,
  uv: 4,
  sunrise: DateTime(2027, 1, 9, 7),
  sunset: DateTime(2027, 1, 9, 17, 30),
);

TrekWindow _verdict(WeatherDay day) => trekWindow(
  WeatherReport(now: day.at(_winter), days: [day], source: WeatherSource.live, fetchedAt: _winter),
  _trek,
);

void main() {
  group('sun', () {
    test('rises and sets when the almanac says', () {
      // Leh on the longest day, Kanyakumari on the shortest, and a spring day
      // in Delhi: both ends of the country and of the year.
      final leh = SunTimes.at(34.1526, 77.5771, DateTime(2026, 6, 21));
      expect(leh.sunrise, _around(DateTime(2026, 6, 21, 5, 11)));
      expect(leh.sunset, _around(DateTime(2026, 6, 21, 19, 33)));
      final south = SunTimes.at(8.0883, 77.5385, DateTime(2026, 12, 21));
      expect(south.sunrise, _around(DateTime(2026, 12, 21, 6, 30)));
      expect(south.sunset, _around(DateTime(2026, 12, 21, 18, 6)));
    });

    test('rises in the east, north of it in summer and south of it in winter', () {
      final summer = SunTimes.at(30, 79, DateTime(2026, 6, 21));
      final winter = SunTimes.at(30, 79, DateTime(2026, 12, 21));
      final equinox = SunTimes.at(30, 79, DateTime(2026, 3, 21));
      expect(summer.sunriseAzimuth, inInclusiveRange(60, 64));
      expect(winter.sunriseAzimuth, inInclusiveRange(115, 119));
      expect(equinox.sunriseAzimuth, closeTo(90, 1.2));
      expect(equinox.sunsetAzimuth, closeTo(270, 1.2));
    });

    test('the day is longer in summer everywhere in India', () {
      for (final lat in [7.0, 15.0, 23.0, 31.0, 35.0]) {
        final summer = SunTimes.at(lat, 78, DateTime(2026, 6, 21)).daylight;
        final winter = SunTimes.at(lat, 78, DateTime(2026, 12, 21)).daylight;
        expect(summer, greaterThan(winter), reason: 'at $lat°');
      }
    });
  });

  group('moon', () {
    // Eclipses pin it down: the sun's only at new moon, the moon's only at full.
    test('is new at a solar eclipse', () {
      for (final eclipse in [
        DateTime.utc(2024, 4, 8, 18, 21),
        DateTime.utc(2026, 8, 12, 17, 37),
        DateTime.utc(2027, 8, 2, 10, 5),
      ]) {
        final phase = moonPhaseAt(eclipse);
        expect(phase < .5 ? phase : 1 - phase, lessThan(.004), reason: '$eclipse');
        expect(MoonShape.of(phase), MoonShape.newMoon);
        expect(moonlight(phase), lessThan(.01));
      }
    });

    test('is full at a lunar eclipse', () {
      for (final eclipse in [DateTime.utc(2025, 9, 7, 18, 9), DateTime.utc(2026, 3, 3, 11, 38)]) {
        expect(moonPhaseAt(eclipse), closeTo(.5, .004), reason: '$eclipse');
        expect(MoonShape.of(moonPhaseAt(eclipse)), MoonShape.full);
      }
    });
  });

  group('forecast', () {
    test('asks for the mountain and nothing else', () {
      final uri = OpenMeteoClient.uriFor(_trek.high);
      expect(uri.host, 'api.open-meteo.com');
      expect(uri.queryParameters['elevation'], '${_trek.high.altitudeM}');
      expect(uri.queryParameters['timezone'], 'Asia/Kolkata');
      expect(
        uri.queryParameters.keys,
        unorderedEquals([
          'latitude',
          'longitude',
          'elevation',
          'current',
          'daily',
          'timezone',
          'forecast_days',
        ]),
      );
    });

    test('is read, and a day with a hole in it left out', () {
      final report = OpenMeteoClient.parse(_answer(), now: _winter);
      expect(report.isLive, isTrue);
      expect(report.now.tempC, -9.4);
      expect(report.now.kind, WeatherKind.clear);
      expect(report.days, hasLength(6));
      expect(report.days[2].kind, WeatherKind.snow);
      expect(report.days[2].snowCm, 6.3);
      expect(report.today.sunrise, DateTime(2027, 1, 9, 7, 2));
      expect(report.dayOn(DateTime(2027, 1, 11, 18))!.kind, WeatherKind.snow);
      expect(report.dayOn(DateTime(2027, 2)), isNull);
    });

    test('survives being saved', () {
      final report = OpenMeteoClient.parse(_answer(), now: _winter);
      final again = WeatherReport.fromJson(
        jsonDecode(jsonEncode(report.toJson())) as Map<String, Object?>,
      );
      expect(
        again.days.map((d) => (d.date, d.kind, d.minC, d.sunset)),
        report.days.map((d) => (d.date, d.kind, d.minC, d.sunset)),
      );
      expect(again.fetchedAt, report.fetchedAt);
      expect(again.now.feelsC, report.now.feelsC);
    });

    test('knows every WMO code it can get', () {
      const kinds = {
        WeatherKind.clear: [0, 1],
        WeatherKind.partly: [2],
        WeatherKind.cloudy: [3],
        WeatherKind.fog: [45, 48],
        WeatherKind.drizzle: [51, 53, 55, 56, 57],
        WeatherKind.rain: [61, 63, 65, 66, 67, 80, 81, 82],
        WeatherKind.snow: [71, 73, 75, 77, 85, 86],
        WeatherKind.thunder: [95, 96, 99],
      };
      for (final MapEntry(key: kind, value: codes) in kinds.entries) {
        for (final code in codes) {
          expect(WeatherKind.fromCode(code), kind, reason: '$code');
        }
      }
    });
  });

  group('provider', () {
    late DateTime now;
    late MemoryJsonStore store;
    var calls = 0;

    setUp(() {
      now = _winter;
      store = MemoryJsonStore();
      calls = 0;
    });

    ProviderContainer open(Future<http.Response> Function() answer) {
      final container = ProviderContainer(
        overrides: [
          jsonStoreProvider.overrideWithValue(store),
          clockProvider.overrideWith(
            (ref) =>
                () => now,
          ),
          httpClientProvider.overrideWithValue(
            MockClient((_) {
              calls++;
              return answer();
            }),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    Future<http.Response> good() async => http.Response(jsonEncode(_answer()), 200);
    Future<http.Response> down() async => http.Response('{"error":true}', 503);

    test('gives the forecast when there is one', () async {
      final report = await open(good).read(weatherProvider(_trek.id).future);
      expect(report!.source, WeatherSource.live);
      expect(calls, 1);
    });

    test('falls back to the season without asking again and again', () async {
      for (final answer in [
        down,
        () async => http.Response('not json', 200),
        () async => http.Response('{"current":{}}', 200),
        () async => throw http.ClientException('offline'),
      ]) {
        calls = 0;
        final container = open(answer);
        final report = await container.read(weatherProvider(_trek.id).future);
        expect(report!.source, WeatherSource.seasonal);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(calls, 1);
      }
    });

    test('keeps the last forecast for when there is no signal', () async {
      await open(good).read(weatherProvider(_trek.id).future);
      now = now.add(const Duration(hours: 26));
      final later = (await open(down).read(weatherProvider(_trek.id).future))!;
      expect(later.source, WeatherSource.live);
      expect(later.fetchedAt, _winter, reason: 'an old forecast must say that it is old');
      expect(later.today.date, DateTime(2027, 1, 10));
      expect(later.now.tempC, inInclusiveRange(later.today.minC, later.today.maxC));

      now = now.add(const Duration(days: 3));
      final tooLate = (await open(down).read(weatherProvider(_trek.id).future))!;
      expect(tooLate.source, WeatherSource.seasonal);
    });

    test('asks again when somebody comes back after a while, and not before', () async {
      final container = open(good);
      final weather = weatherProvider(_trek.id);
      var screen = container.listen(weather, (_, _) {});
      await container.read(weather.future);

      Future<void> comeBackAfter(Duration away) async {
        screen.close();
        await pumpEventQueue();
        now = now.add(away);
        screen = container.listen(weather, (_, _) {});
        await pumpEventQueue();
        await container.read(weather.future);
      }

      await comeBackAfter(const Duration(minutes: 5));
      expect(calls, 1);
      await comeBackAfter(const Duration(minutes: 40));
      expect(calls, 2);
    });

    test('asks again when the app comes back to the front after a while', () async {
      // The page was open all along: home never leaves the screen.
      final container = open(good);
      final weather = weatherProvider(_trek.id);
      container.listen(weather, (_, _) {});
      await container.read(weather.future);

      Future<void> wakeAfter(Duration away) async {
        now = now.add(away);
        container.invalidate(clockProvider);
        await pumpEventQueue();
        await container.read(weather.future);
      }

      await wakeAfter(const Duration(minutes: 5));
      expect(calls, 1);
      await wakeAfter(const Duration(hours: 24));
      expect(calls, 2);
      await wakeAfter(const Duration(minutes: 5));
      expect(calls, 2);
    });

    test('stays on the phone when live weather is off', () async {
      final container = open(good);
      container.read(settingsProvider.notifier).change((s) => s.copyWith(liveWeather: false));
      final report = await container.read(weatherProvider(_trek.id).future);
      expect(report!.source, WeatherSource.seasonal);
      expect(calls, 0);
    });

    test('has nothing for a trek that is not there', () async {
      expect(await open(good).read(weatherProvider('nowhere').future), isNull);
      expect(calls, 0);
    });
  });

  group('season', () {
    test('is believable on every trek in every month', () {
      for (final trek in catalogTreks) {
        for (var month = 1; month <= 12; month++) {
          final report = seasonalEstimate(trek, DateTime(2027, month, 12, 9));
          final day = report.today;
          final where = '${trek.id} in month $month';
          expect(day.minC, lessThan(day.maxC), reason: where);
          expect(day.minC, inInclusiveRange(-45, 32), reason: where);
          expect(day.maxC, inInclusiveRange(-35, 42), reason: where);
          expect(day.rainPct, inInclusiveRange(0, 100), reason: where);
          expect(day.uv, inInclusiveRange(0, 20), reason: where);
          expect(report.isLive, isFalse);
          expect(
            report.days.map((d) => (d.kind, d.minC, d.maxC, d.rainPct)).toSet(),
            hasLength(1),
            reason: 'an estimate must not pretend to know Tuesday from Wednesday',
          );
        }
      }
    });

    test('is near the trek’s own typical night in season', () {
      for (final trek in catalogTreks) {
        final nights = [
          for (final month in trek.bestMonths)
            seasonalEstimate(trek, DateTime(2027, month, 15, 9)).today.minC,
        ];
        final mean = nights.reduce((a, b) => a + b) / nights.length;
        expect(mean, closeTo(trek.nightTempC, 1.5), reason: trek.id);
      }
    });

    test('the Sahyadri is wet in July and dry in January', () {
      final fort = catalogTreks.firstWhere((trek) => trek.region == TrekRegion.sahyadri);
      expect(seasonalEstimate(fort, DateTime(2027, 7, 15)).today.kind, WeatherKind.rain);
      expect(seasonalEstimate(fort, DateTime(2027, 1, 15)).today.kind, WeatherKind.clear);
    });
  });

  group('verdict', () {
    test('a calm clear day is good and needs no reasons', () {
      final window = _verdict(_day());
      expect(window.verdict, Verdict.good);
      expect(window.reasons, isEmpty);
    });

    test('each hazard is called at its threshold', () {
      final cases = <(WeatherDay, Verdict)>[
        (_day(kind: WeatherKind.thunder), Verdict.avoid),
        (_day(kind: WeatherKind.fog), Verdict.care),
        (_day(kind: WeatherKind.snow, snow: 1.5), Verdict.good),
        (_day(kind: WeatherKind.snow, snow: 2), Verdict.care),
        (_day(kind: WeatherKind.snow, snow: 15), Verdict.avoid),
        (_day(kind: WeatherKind.rain, rain: 15), Verdict.good),
        (_day(kind: WeatherKind.rain, rain: 15.6), Verdict.care),
        (_day(kind: WeatherKind.rain, rain: 64.5), Verdict.avoid),
        (_day(wind: 29), Verdict.good),
        (_day(wind: 30), Verdict.care),
        (_day(wind: 50), Verdict.avoid),
        (_day(wind: 20, gusts: 65), Verdict.avoid),
        (_day(minC: -12, maxC: -2, wind: 15), Verdict.care),
        (_day(minC: -20, maxC: -9, wind: 25), Verdict.avoid),
        (_day(minC: 22, maxC: 34), Verdict.care),
        (_day(minC: 26, maxC: 41), Verdict.avoid),
      ];
      for (final (i, (day, verdict)) in cases.indexed) {
        expect(_verdict(day).verdict, verdict, reason: 'case $i');
        expect(_verdict(day).reasons.isEmpty, verdict == Verdict.good, reason: 'case $i');
      }
    });

    test('cold is written with a real minus', () {
      for (final day in [
        _day(minC: -12, maxC: -2, wind: 15),
        _day(minC: -20, maxC: -9, wind: 25),
      ]) {
        final reason = _verdict(day).reasons.single;
        expect(reason, contains('like −'));
        expect(reason, isNot(contains('-')));
      }
    });

    test('the worst comes first', () {
      final window = _verdict(_day(kind: WeatherKind.thunder, rain: 20, wind: 35));
      expect(window.verdict, Verdict.avoid);
      expect(window.reasons.first, startsWith('Thunderstorms'));
      expect(window.reasons, hasLength(3));
    });

    test('a clear day does not make a month to stay away from a good one', () {
      for (final trek in catalogTreks) {
        for (var month = 1; month <= 12; month++) {
          final at = DateTime(2027, month, 12, 9);
          final day = _day(date: at.dateOnly);
          final window = trekWindow(
            WeatherReport(now: day.at(at), days: [day], source: WeatherSource.live, fetchedAt: at),
            trek,
          );
          final reason = '${trek.id} in month $month';
          expect(window.sky, Verdict.good, reason: reason);
          if (trek.avoidMonths.contains(month)) {
            expect(window.verdict, Verdict.avoid, reason: reason);
            expect(window.reasons.single, contains('stay away'), reason: reason);
          } else if (trek.isInSeason(month)) {
            expect(window.verdict, Verdict.good, reason: reason);
            expect(window.reasons, isEmpty, reason: reason);
          } else {
            expect(window.verdict, Verdict.care, reason: reason);
            expect(window.reasons.single, contains('outside the best season'), reason: reason);
          }
        }
      }
    });

    test('a month out of season comes after a storm and before a stiff wind', () {
      final trek = catalogTreks.firstWhere(
        (trek) => !trek.isInSeason(1) && !trek.avoidMonths.contains(1),
      );
      TrekWindow on(WeatherDay day) => trekWindow(
        WeatherReport(
          now: day.at(_winter),
          days: [day],
          source: WeatherSource.live,
          fetchedAt: _winter,
        ),
        trek,
      );
      final storm = on(_day(kind: WeatherKind.thunder));
      expect(storm.verdict, Verdict.avoid);
      expect(storm.reasons.first, startsWith('Thunderstorms'));
      expect(storm.reasons.last, contains('outside the best season'));
      final wind = on(_day(wind: 35));
      expect(wind.verdict, Verdict.care);
      expect(wind.reasons.first, contains('outside the best season'));
      expect(wind.reasons.last, startsWith('Wind'));
    });

    test('a season is never called a forecast', () {
      for (final trek in catalogTreks) {
        for (final month in trek.avoidMonths) {
          final window = trekWindow(seasonalEstimate(trek, DateTime(2027, month, 12)), trek);
          expect(window.verdict, Verdict.avoid, reason: '${trek.id} in month $month');
        }
        for (final month in trek.bestMonths) {
          final window = trekWindow(seasonalEstimate(trek, DateTime(2027, month, 12)), trek);
          expect(window.verdict, Verdict.good, reason: '${trek.id} in month $month');
        }
      }
    });
  });

  test('wind chill follows the published table', () {
    // Environment Canada's table: -10 °C in 20 km/h feels like -18.
    expect(windChill(-10, 20), closeTo(-17.9, .2));
    expect(windChill(-25, 30), closeTo(-39.1, .3));
    expect(windChill(15, 40), 15);
  });
}
