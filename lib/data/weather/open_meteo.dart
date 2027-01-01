import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/json.dart';
import '../../domain/models/trek.dart';
import 'weather.dart';

/// Forecasts from open-meteo.com. Free for non-commercial use, no key, and the
/// only thing sent is where the mountain is.
class OpenMeteoClient {
  OpenMeteoClient(this._http);

  final http.Client _http;

  static const patience = Duration(seconds: 8);

  /// Seven days at [spot]. Throws when there is no answer or it makes no
  /// sense.
  Future<WeatherReport> forecast(GeoSpot spot, {required DateTime now}) async {
    final response = await _http.get(uriFor(spot)).timeout(patience);
    if (response.statusCode != 200) {
      throw http.ClientException('The forecast answered ${response.statusCode}');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Json) throw const FormatException('The forecast is not an object');
    return parse(body, now: now);
  }

  static Uri uriFor(GeoSpot spot) => Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': spot.lat.toStringAsFixed(4),
    'longitude': spot.lng.toStringAsFixed(4),
    // Without this the forecast is for the average height of the grid cell,
    // which can be 1,000 m below a summit.
    'elevation': '${spot.altitudeM}',
    'current':
        'temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,'
        'wind_speed_10m',
    'daily':
        'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,'
        'precipitation_sum,snowfall_sum,wind_speed_10m_max,wind_gusts_10m_max,uv_index_max,'
        'sunrise,sunset',
    'timezone': 'Asia/Kolkata',
    'forecast_days': '7',
  });

  static WeatherReport parse(Json body, {required DateTime now}) {
    final current = body.object('current');
    final daily = body.object('daily');
    if (current == null || daily == null) {
      throw const FormatException('The forecast is missing its days');
    }

    double? number(String key, int i) {
      final column = daily[key];
      if (column is! List || i >= column.length) return null;
      final value = column[i];
      return value is num ? value.toDouble() : null;
    }

    DateTime? time(String key, int i) {
      final column = daily[key];
      if (column is! List || i >= column.length) return null;
      final value = column[i];
      return value is String ? DateTime.tryParse(value) : null;
    }

    final dates = daily['time'];
    final days = <WeatherDay>[
      if (dates is List)
        for (var i = 0; i < dates.length; i++)
          // A day without its basics is left out rather than shown as 0 °C.
          if ((
                time('time', i),
                number('weather_code', i),
                number('temperature_2m_min', i),
                number('temperature_2m_max', i),
                time('sunrise', i),
                time('sunset', i),
              )
              case (
                final date?,
                final code?,
                final minC?,
                final maxC?,
                final sunrise?,
                final sunset?,
              ))
            WeatherDay(
              date: date,
              kind: WeatherKind.fromCode(code.round()),
              minC: minC,
              maxC: maxC,
              rainPct: (number('precipitation_probability_max', i) ?? 0).round().clamp(0, 100),
              rainMm: number('precipitation_sum', i),
              snowCm: number('snowfall_sum', i),
              windKmh: number('wind_speed_10m_max', i) ?? 0,
              gustKmh: number('wind_gusts_10m_max', i),
              uv: number('uv_index_max', i) ?? 0,
              sunrise: sunrise,
              sunset: sunset,
            ),
    ];
    final temp = current.realOrNull('temperature_2m');
    if (days.isEmpty || temp == null) {
      throw const FormatException('The forecast is missing its days');
    }
    return WeatherReport(
      now: WeatherNow(
        kind: WeatherKind.fromCode(current.whole('weather_code', 3)),
        tempC: temp,
        feelsC: current.real('apparent_temperature', temp),
        windKmh: current.real('wind_speed_10m'),
        humidity: current.whole('relative_humidity_2m'),
        isDay: current.whole('is_day', 1) == 1,
      ),
      days: days,
      source: WeatherSource.live,
      fetchedAt: now,
    );
  }
}
