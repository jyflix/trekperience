/// What each month is good for in the hills, and what it is not. No widgets.
library;

import '../../core/scenery/scene_spec.dart';
import '../../core/util/format.dart';
import '../../data/weather/seasonal.dart';
import '../../data/weather/sun_times.dart';
import '../../domain/domain.dart';

/// What the season is like up there, in one line.
String rituLine(Ritu ritu) => switch (ritu) {
  Ritu.vasant => 'Buransh in flower on the lower trails, snow still on the passes.',
  Ritu.grishma => 'The snow draws back and the first high passes open.',
  Ritu.varsha =>
    'Rain on the Ghats and the outer Himalaya. Ladakh and Spiti lie behind the ranges and stay '
        'mostly dry.',
  Ritu.sharad => 'The rain leaves, the air clears, and the far ranges come out.',
  Ritu.hemant => 'Cold, still nights and the first snow up high. The Sahyadri turns dry.',
  Ritu.shishir => 'Deep snow on the high trails. Forts, coasts and the south are at their best.',
};

/// One meadow under the big peaks, in all twelve months. They share a seed, so
/// it stays the same place while its snow, flowers, air and light change.
SceneSpec sceneOf(int month) {
  const place = SceneSpec(
    seed: 41,
    land: Landform.alpine,
    ground: Ground.meadow,
    flora: Flora.conifer,
    relief: .62,
    landmarks: {Landmark.river},
  );
  return switch (month) {
    1 => place.copyWith(ground: Ground.snow, snowline: 1, hour: 8.4),
    2 => place.copyWith(ground: Ground.snow, snowline: 1, air: Air.snow, hour: 10),
    3 => place.copyWith(flora: Flora.rhododendron, snowline: .85, hour: 7),
    4 => place.copyWith(flora: Flora.rhododendron, snowline: .65, hour: 9.5),
    5 => place.copyWith(snowline: .5, hour: 12),
    6 => place.copyWith(snowline: .35, air: Air.cloud, hour: 14.5),
    7 => place.copyWith(snowline: .2, air: Air.rain, hour: 13),
    8 => place.copyWith(snowline: .15, air: Air.mist, hour: 10),
    9 => place.copyWith(snowline: .2, air: Air.cloud, hour: 8),
    10 => place.copyWith(snowline: .35, hour: 16.4),
    11 => place.copyWith(snowline: .6, hour: 17.9),
    _ => place.copyWith(ground: Ground.snow, snowline: .9, hour: 6.4),
  };
}

/// Hours between sunrise and sunset in the middle of [month], in Garhwal,
/// where most of the Himalayan treks are.
Duration daylightIn(int month) => SunTimes.at(30.6, 79.3, DateTime(2027, month, 15)).daylight;

/// "−6°", with a real minus sign.
String degrees(num celsius) {
  final round = celsius.round();
  return '${round < 0 ? '−' : ''}${round.abs()}°';
}

/// Why [trek] is a bad idea in [month]: in the words of its own notes where
/// they name the months, else from the snow, rain and cold typical for it.
String avoidReason(Trek trek, int month) {
  for (final note in [trek.accessNote, trek.safetyNote]) {
    if (_shutIn(note, month) case final reason?) return reason;
  }
  if (trek.scene.ground == Ground.ice) return 'No ice strong enough to walk on.';
  final day = seasonalEstimate(trek, DateTime(2027, month, 15)).today;
  final night = degrees(day.minC);
  if (day.rainPct >= 40) {
    final what = day.maxC <= 4 ? 'Snow' : 'Rain';
    final often = (day.rainPct / 10).round();
    return often >= 9 ? '$what almost every day.' : '$what on about $often days in 10.';
  }
  if (PackingList.conditionsFor(trek, month).contains(GearWhen.snow)) {
    return 'Snow on the trail, and nights near $night.';
  }
  if (day.minC <= -5) return 'Nights near $night at camp.';
  return 'Usually shut or unsafe in ${Format.month(month)}.';
}

/// The part of [note] that says the trail is shut in [month].
String? _shutIn(String note, int month) {
  for (final sentence in note.split(RegExp(r'(?<=\.)\s+(?=[A-Z0-9])'))) {
    // The shortest part that still says it.
    for (final part in [...sentence.split(RegExp(r'[;:]\s+')), sentence]) {
      if (!_saysShut(part, month)) continue;
      var text = part.split(', while ').first.trim();
      // A part may end inside a bracket that its sentence closes later.
      if (!text.contains(')')) text = text.split(' (').first;
      if (!text.endsWith('.')) text = '$text.';
      return text[0].toUpperCase() + text.substring(1);
    }
  }
  return null;
}

final _month = RegExp(
  '\\b(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|June?|July?|Aug(?:ust)?|'
  'Sept?(?:ember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\\b',
);
final _shut = RegExp(
  r'\b(shuts?|closed?|closes|closure|under snow|no permits|blocked)\b',
  caseSensitive: false,
);
final _open = RegExp(r'\bopens?\b', caseSensitive: false);

/// What may stand between the two ends of a stretch of months.
final _until = RegExp(r'^[^.;]{0,24}\b(?:to|until)\b[^.;]{0,16}$|^\s+and\s+$');

/// Whether [text] names a stretch of months with [month] in it and says the
/// trail is shut then, or one without it and says the trail is open then.
bool _saysShut(String text, int month) {
  final shut = _shut.hasMatch(text), open = !shut && _open.hasMatch(text);
  if (!shut && !open) return false;
  final named = [..._month.allMatches(text)];
  for (var i = 0; i + 1 < named.length; i++) {
    final a = named[i], b = named[i + 1];
    if (!_until.hasMatch(text.substring(a.end, b.start))) continue;
    final from = _numberOf(a[0]!), to = _numberOf(b[0]!);
    final inside = from <= to ? month >= from && month <= to : month >= from || month <= to;
    if (inside == shut) return true;
  }
  return false;
}

int _numberOf(String word) =>
    const [
      'jan',
      'feb',
      'mar',
      'apr',
      'may',
      'jun',
      'jul',
      'aug',
      'sep',
      'oct',
      'nov',
      'dec',
    ].indexOf(word.substring(0, 3).toLowerCase()) +
    1;
