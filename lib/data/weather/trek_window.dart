import '../../domain/models/trek.dart';
import 'weather.dart';

enum Verdict {
  good('Good to go'),
  care('Go with care'),
  avoid('Better not');

  const Verdict(this.label);

  final String label;
}

/// Whether the weather on one day is fit for a trek, and why.
///
/// It is about the weather and nothing else: a closed trek can have a perfect
/// sky, so show its access first. It never outranks the leader or an official
/// warning.
class TrekWindow {
  const TrekWindow(this.verdict, this.reasons);

  final Verdict verdict;

  /// Most serious first, each a full sentence. Empty when nothing stands out.
  final List<String> reasons;
}

TrekWindow trekWindow(WeatherReport report, Trek trek, {WeatherDay? on}) =>
    report.isLive ? _fromForecast(on ?? report.today) : _fromSeason(trek, report.today);

TrekWindow _fromForecast(WeatherDay day) {
  final avoid = <String>[], care = <String>[];
  final wind = day.windKmh.round(), gusts = (day.gustKmh ?? 0).round();
  final snow = day.snowCm ?? 0, rain = day.rainMm ?? 0;

  if (day.kind == WeatherKind.thunder) {
    avoid.add('Thunderstorms. Stay off ridges, passes and open meadows.');
  }
  if (snow >= 15) {
    avoid.add('${snow.round()} cm of new snow. It can hide the trail and close the way back.');
  } else if (snow >= 2) {
    care.add('${snow.round()} cm of new snow. Gaiters and microspikes matter today.');
  }
  // India's weather office calls 64.5 mm in a day heavy rain, and 15.6 mm
  // moderate. Snow counts towards the same total, so it is left out here.
  if (snow < 2) {
    if (rain >= 64.5) {
      avoid.add('Heavy rain, ${rain.round()} mm. Streams rise fast and slopes come down.');
    } else if (rain >= 15.6) {
      care.add('${rain.round()} mm of rain. Cross streams early and expect slick rock.');
    }
  }
  if (gusts >= 65 || wind >= 50) {
    avoid.add('Wind up to ${gusts > wind ? gusts : wind} km/h. Too strong for a ridge.');
  } else if (gusts >= 45 || wind >= 30) {
    care.add('Wind up to ${gusts > wind ? gusts : wind} km/h on open ground.');
  }
  final chill = windChill(day.minC, day.windKmh).round();
  if (chill <= -28) {
    avoid.add('It will feel like $chill °C. Bare skin can freeze within half an hour.');
  } else if (chill <= -15) {
    care.add('It will feel like $chill °C before dawn. Cover hands, ears and face.');
  }
  if (day.maxC >= 40) {
    avoid.add('${day.maxC.round()} °C by afternoon. Too hot to climb.');
  } else if (day.maxC >= 34) {
    care.add('${day.maxC.round()} °C by afternoon. Start before sunrise and carry more water.');
  }
  if (day.kind == WeatherKind.fog) {
    care.add('Fog. Keep the group together and the trail marks in sight.');
  }
  return TrekWindow(
    avoid.isNotEmpty
        ? Verdict.avoid
        : care.isNotEmpty
        ? Verdict.care
        : Verdict.good,
    [...avoid, ...care],
  );
}

TrekWindow _fromSeason(Trek trek, WeatherDay typical) {
  final month = typical.date.month;
  final name = _months[month - 1];
  final wetDays = (typical.rainPct / 10).round();
  final wet =
      '$name usually has ${typical.maxC <= 2 ? 'snow' : 'rain'} on about '
      '$wetDays days in 10.';
  if (trek.avoidMonths.contains(month)) {
    return TrekWindow(Verdict.avoid, [
      '$name is a month to stay away from this trek.',
      if (wetDays >= 3) wet,
    ]);
  }
  if (trek.isInSeason(month)) {
    return TrekWindow(Verdict.good, ['$name is in season here.', if (wetDays >= 3) wet]);
  }
  return TrekWindow(Verdict.care, ['$name is outside the best season.', if (wetDays >= 3) wet]);
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
