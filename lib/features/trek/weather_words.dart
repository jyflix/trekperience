import '../../core/util/format.dart';
import '../../data/weather/trek_window.dart';
import '../../data/weather/weather.dart';
import '../../domain/dates.dart';
import '../../domain/models/trek.dart';

/// "−9°", with a proper minus.
String degrees(num celsius) =>
    '${celsius.round()}°'.replaceFirst('-', '−').replaceFirst('−0°', '0°');

/// "−9 °C", for a sentence.
String celsius(num value) => '${degrees(value).replaceFirst('°', '')}\u00a0°C';

/// A typical day, from the seasonal estimate.
String nightAndDay(WeatherDay day) => 'Nights ${degrees(day.minC)}, days ${degrees(day.maxC)}';

/// Where the numbers come from and how old they are. Always on screen next to
/// them.
String weatherSource(WeatherReport report, DateTime now) => report.isLive
    ? 'Open-Meteo, ${Format.ago(report.fetchedAt, now)}'
    : 'Typical for ${Format.month(report.today.date.month)}. Not a forecast.';

/// Whether it will be good up there, in two or three words.
///
/// On a trail that is shut it speaks of the weather only. "Good to go" next to
/// "closed" would be read by someone in a hurry.
String verdictInWords(WeatherReport report, Trek trek, Verdict verdict) {
  final isBlocked = trek.access == Access.closed || trek.access == Access.restricted;
  if (!report.isLive) {
    return switch (verdict) {
      Verdict.good => 'Usually good',
      Verdict.care => 'Not the best month',
      Verdict.avoid => 'Better not',
    };
  }
  if (!isBlocked) return verdict.label;
  return switch (verdict) {
    Verdict.good => 'Fair weather',
    Verdict.care => 'Mixed weather',
    Verdict.avoid => 'Bad weather',
  };
}

/// "Today", "Tomorrow", "Tue, 12 Jan".
String dayInWords(DateTime date, DateTime now) {
  if (date.isSameDay(now)) return 'Today';
  return date.isSameDay(now.dateOnly.plusDays(1)) ? 'Tomorrow' : Format.day(date);
}

/// What falls from the sky on [day].
String _falls(WeatherDay day) {
  if (day.kind == WeatherKind.snow || (day.snowCm ?? 0) > 0) return 'Snow';
  return (day.rainMm ?? 0) < 1 && day.maxC <= 1 ? 'Snow' : 'Rain';
}

/// "Snow 80%, 12 cm" or "Rain 20%".
String fallInWords(WeatherDay day) {
  final snow = day.snowCm ?? 0, rain = day.rainMm ?? 0;
  final amount = snow >= 1
      ? ', ${snow.round()} cm'
      : rain >= 1 && snow == 0
      ? ', ${rain.round()} mm'
      : '';
  return '${_falls(day)} ${day.rainPct}%$amount';
}

/// "Wind 14 km/h", or "Wind up to 58 km/h" when the gusts are what counts.
String windInWords(WeatherDay day) {
  final gust = (day.gustKmh ?? 0).round(), wind = day.windKmh.round();
  return gust > wind ? 'Wind up to $gust km/h' : 'Wind $wind km/h';
}

/// Whether the walk spends a night on the way, and so has a high camp.
bool hasCamp(Trek trek) => trek.itinerary.length > 1;

/// The height the numbers of [report] are for. A forecast is for the highest
/// point, a seasonal estimate for the highest camp.
int heightOf(WeatherReport report, Trek trek) {
  if (report.isLive) return trek.high.altitudeM;
  final nights = trek.itinerary.take(trek.itinerary.length - 1).map((day) => day.toM);
  return nights.isEmpty ? trek.high.altitudeM : nights.reduce((a, b) => a > b ? a : b);
}
