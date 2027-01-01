import '../../core/util/format.dart';
import '../../data/weather/weather.dart';

/// "−9°", with a proper minus.
String degrees(num celsius) =>
    '${celsius.round()}°'.replaceFirst('-', '−').replaceFirst('−0°', '0°');

/// "−9 °C", for a sentence.
String celsius(num value) => '${degrees(value).replaceFirst('°', '')} °C';

/// A typical day, from the seasonal estimate.
String nightAndDay(WeatherDay day) => 'Nights ${degrees(day.minC)}, days ${degrees(day.maxC)}';

/// Where the numbers come from and how old they are. Always on screen next to
/// them.
String weatherSource(WeatherReport report, DateTime now) => report.isLive
    ? 'Open-Meteo, ${Format.ago(report.fetchedAt, now)}'
    : 'Typical for ${Format.month(report.today.date.month)}. Not a forecast.';
