import '../../core/util/format.dart';
import '../../domain/models/trek.dart';
import 'weather.dart';

enum Verdict {
  good('Good to go'),
  care('Go with care'),
  avoid('Better not');

  const Verdict(this.label);

  final String label;
}

/// Whether one day is fit for a trek, by its month and its weather, and why.
///
/// It knows nothing of access: a closed trek can have a perfect sky, so show
/// that first. It never outranks the leader or an official warning.
class TrekWindow {
  const TrekWindow(this.verdict, this.reasons, {Verdict? sky}) : sky = sky ?? verdict;

  /// The month and the sky, whichever is worse. A clear day does not make a
  /// month to stay away from a good one.
  final Verdict verdict;

  /// The sky alone.
  final Verdict sky;

  /// Most serious first, each a full sentence. Empty when nothing stands out.
  final List<String> reasons;
}

TrekWindow trekWindow(WeatherReport report, Trek trek, {WeatherDay? on}) {
  if (!report.isLive) return _fromSeason(trek, report.today);
  final day = on ?? report.today;
  final sky = _fromForecast(day);
  final (season, why) = _month(trek, day.date.month);
  if (season == Verdict.good) return sky;
  return TrekWindow(
    season.index > sky.verdict.index ? season : sky.verdict,
    // Most serious first, and of two that weigh the same the month.
    season.index < sky.verdict.index ? [...sky.reasons, why] : [why, ...sky.reasons],
    sky: sky.verdict,
  );
}

/// What the month says before anybody has looked at the sky.
(Verdict, String) _month(Trek trek, int month) {
  final name = Format.month(month);
  if (trek.avoidMonths.contains(month)) {
    return (Verdict.avoid, '$name is a month to stay away from this trek.');
  }
  return trek.isInSeason(month)
      ? (Verdict.good, '$name is in season here.')
      : (Verdict.care, '$name is outside the best season.');
}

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
    avoid.add(
      'It will feel like ${Format.celsius(chill)}. Bare skin can freeze within half an hour.',
    );
  } else if (chill <= -15) {
    care.add('It will feel like ${Format.celsius(chill)} before dawn. Cover hands, ears and face.');
  }
  if (day.maxC >= 40) {
    avoid.add('${Format.celsius(day.maxC)} by afternoon. Too hot to climb.');
  } else if (day.maxC >= 34) {
    care.add(
      '${Format.celsius(day.maxC)} by afternoon. Start before sunrise and carry more water.',
    );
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
  final (verdict, why) = _month(trek, typical.date.month);
  final wetDays = (typical.rainPct / 10).round();
  return TrekWindow(verdict, [
    why,
    if (wetDays >= 3)
      '${Format.month(typical.date.month)} usually has ${typical.maxC <= 2 ? 'snow' : 'rain'} '
          'on about $wetDays days in 10.',
  ]);
}
