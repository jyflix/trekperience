import 'dart:math' as math;

import '../../core/scenery/scene_spec.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// What someone hopes to see.
enum Wish {
  snow('Snow'),
  lakes('Lakes'),
  forest('Forest'),
  forts('Forts'),
  culture('Living culture'),
  sea('The sea');

  const Wish(this.label);

  final String label;

  /// Inside a sentence.
  String get word => switch (this) {
    sea => 'sea',
    _ => label.toLowerCase(),
  };
}

/// How much someone walks or climbs today.
enum Legs {
  still('Mostly sitting'),
  walks('A walk now and then'),
  strong('Long walks or stairs most weeks'),
  trekked('I trek for days at a time');

  const Legs(this.label);

  final String label;
}

/// The highest place someone has spent a night, by the most we can count on.
enum Slept {
  plains(0),
  hills(2500),
  high(3500),
  veryHigh(4500);

  const Slept(this.metres);

  final int metres;
}

/// The part of the country someone starts from.
enum Home {
  north('The north'),
  west('The west'),
  south('The south'),
  east('The east or north-east'),
  anywhere('I will travel anywhere');

  const Home(this.label);

  final String label;
}

/// Six answers, which is all that [findMatches] looks at.
class MatchAnswers {
  const MatchAnswers({
    required this.days,
    required this.month,
    required this.legs,
    required this.slept,
    this.wishes = const {},
    this.home = Home.anywhere,
  });

  /// The most days there are.
  final int days;
  final int month;
  final Legs legs;
  final Slept slept;
  final Set<Wish> wishes;
  final Home home;

  /// Anyone who does not already trek is treated as new to it.
  bool get isFirstTimer => legs != Legs.trekked;
}

/// How a trek sits with the days and the month that were asked for.
enum Fit {
  /// In season, and short enough.
  now,

  /// In season, but it takes more days than there are.
  longer,

  /// Its season is in another month.
  later,
}

class TrekMatch {
  const TrekMatch({
    required this.trek,
    required this.fit,
    required this.found,
    required this.seasonFrom,
    required this.score,
  });

  final Trek trek;
  final Fit fit;

  /// The wishes this trek can keep.
  final Set<Wish> found;

  /// The next month of its season, counted from the one asked for.
  final int seasonFrom;

  /// Only useful for comparing matches with each other.
  final double score;
}

/// The best [count] treks for [answers], best first.
///
/// Some things are not a matter of taste and are never traded against a wish:
/// a closed trek is not offered at all, a first-timer is not sent to a
/// difficult one, and nobody who has only slept low is sent where altitude
/// sickness is likely. What is out of season comes after everything that is in
/// season, so it can fill a list but never lead it. Treks with restrictions or
/// under an avalanche warning come last among those that fit.
List<TrekMatch> findMatches(List<Trek> treks, MatchAnswers answers, {int count = 3}) {
  final matches = [
    for (final (i, trek) in treks.indexed)
      if (_allowed(trek, answers)) _match(trek, answers, i),
  ]..sort((a, b) => b.score.compareTo(a.score));
  return matches.take(count).toList();
}

bool _allowed(Trek trek, MatchAnswers answers) =>
    !trek.isClosed && trek.bestMonths.isNotEmpty && _suits(trek, answers);

/// Whether someone with these legs and nights behind them can take it on.
bool _suits(Trek trek, MatchAnswers answers) {
  final hardest = !answers.isFirstTimer
      ? (answers.slept == Slept.veryHigh ? Difficulty.expert : Difficulty.difficult)
      : Difficulty.moderate;
  if (trek.difficulty.index > hardest.index) return false;
  return switch (answers.slept) {
    Slept.plains || Slept.hills => trek.amsRisk != AmsRisk.high,
    Slept.high => highestNight(trek) <= 4200,
    Slept.veryHigh => true,
  };
}

TrekMatch _match(Trek trek, MatchAnswers answers, int order) {
  final wait = trek.bestMonths.map((m) => (m - answers.month) % 12).reduce(math.min);
  final extra = math.max(0, trek.days - answers.days);
  final fit = wait > 0 ? Fit.later : (extra > 0 ? Fit.longer : Fit.now);
  final found = answers.wishes.intersection(offers(trek));
  final tier = switch (fit) {
    Fit.now => 2000.0,
    Fit.longer => 1000.0 - extra * 30,
    // Waiting and needing more days as well is the worst of both.
    Fit.later => 0.0 - wait * 25 - extra * 30,
  };
  return TrekMatch(
    trek: trek,
    fit: fit,
    found: found,
    seasonFrom: (answers.month - 1 + wait) % 12 + 1,
    score:
        tier -
        (trek.access == Access.restricted || avalancheAlert(trek, answers.month) ? 400 : 0) +
        _taste(trek, answers, found) -
        // Equal scores keep the order of the catalogue.
        order * .001,
  );
}

/// Whether the access note warns of avalanches, in the months they come down.
bool avalancheAlert(Trek trek, int month) =>
    const {12, 1, 2, 3}.contains(month) && trek.accessNote.toLowerCase().contains('avalanche');

double _taste(Trek trek, MatchAnswers answers, Set<Wish> found) {
  final wished = answers.wishes.length;
  var score = 20.0 * math.min(1, trek.days / math.min(answers.days, 9));
  if (wished > 0) score += found.isEmpty ? -25 : 45 * found.length / wished;
  if (answers.isFirstTimer && trek.beginnerFriendly) score += 15;
  if (trek.access == Access.permitOnly) score -= 6;
  if (answers.slept.metres < 3000 && highestNight(trek) > 3000) score -= 10;
  score += switch ((answers.legs, trek.difficulty)) {
    (Legs.still, Difficulty.moderate) => trek.beginnerFriendly ? -6 : -22,
    (Legs.walks, Difficulty.moderate) => trek.beginnerFriendly ? -2 : -12,
    (Legs.strong, Difficulty.easy) => -4,
    (Legs.trekked, Difficulty.easy) => -10,
    (Legs.trekked, Difficulty.difficult) => 6,
    _ => 0,
  };
  if (answers.home != Home.anywhere) {
    score += homeOf(trek.region) == answers.home
        ? 20
        : switch (answers.days) {
            <= 2 => -40,
            <= 5 => -12,
            _ => -5,
          };
  }
  return score;
}

/// What can be seen on [trek], read from its route, its scene and its
/// highlights.
Set<Wish> offers(Trek trek) {
  final scene = trek.scene;
  final words = [trek.tagline, ...trek.highlights].join(' ');
  bool passes(WaypointKind kind) => trek.waypoints.any((w) => w.kind == kind);
  bool says(String pattern, [String more = '']) =>
      RegExp('\\b($pattern)', caseSensitive: false).hasMatch('$words $more');
  return {
    if (scene.ground == Ground.snow || scene.ground == Ground.ice) Wish.snow,
    if (passes(WaypointKind.lake) || scene.landmarks.contains(Landmark.lake)) Wish.lakes,
    if (scene.ground == Ground.forestFloor || says('forest|shola', trek.flora.join(' ')))
      Wish.forest,
    if (passes(WaypointKind.fort) || scene.landmarks.contains(Landmark.fort) || says(r'forts?\b'))
      Wish.forts,
    if (passes(WaypointKind.monastery) ||
        scene.landmarks.any(
          const {Landmark.monastery, Landmark.temple, Landmark.rootBridge}.contains,
        ) ||
        says('village|homestay|temple|shrine|gurdwara'))
      Wish.culture,
    if (passes(WaypointKind.beach) ||
        scene.land == Landform.coast ||
        scene.landmarks.contains(Landmark.sea))
      Wish.sea,
  };
}

/// The highest place a night is spent, 0 when everyone is home by evening.
int highestNight(Trek trek) {
  if (trek.days < 2) return 0;
  return [
    for (final day in trek.itinerary.take(trek.itinerary.length - 1)) day.toM,
    for (final waypoint in trek.waypoints)
      if (waypoint.kind == WaypointKind.camp) waypoint.altitudeM,
  ].fold(trek.itinerary.isEmpty ? trek.base.altitudeM : 0, math.max);
}

/// Null for the islands, which are a flight away from everyone.
Home? homeOf(TrekRegion region) => switch (region) {
  TrekRegion.garhwal ||
  TrekRegion.kumaon ||
  TrekRegion.himachal ||
  TrekRegion.kashmir ||
  TrekRegion.ladakh => Home.north,
  TrekRegion.sahyadri || TrekRegion.aravalli => Home.west,
  TrekRegion.westernGhats => Home.south,
  TrekRegion.sikkimDarjeeling || TrekRegion.northeast => Home.east,
  TrekRegion.islands => null,
};

/// Why this one, in the words of the answers. [height] writes an altitude in
/// the unit the reader uses.
String reasonFor(TrekMatch match, MatchAnswers answers, {required String Function(num) height}) {
  final TrekMatch(:trek, :found) = match;
  final season = match.fit == Fit.later
      ? 'in season from ${Format.month(match.seasonFrom)}'
      : 'in season in ${Format.month(answers.month)}';
  final night = trek.days < 2
      ? 'no night out'
      : 'sleeps no higher than ${height(highestNight(trek))}';
  final missed = answers.wishes.difference(found);
  return [
    '${daysInWords(trek.days)}, $season, $night.',
    if (found.isEmpty && missed.isNotEmpty)
      'It does not have the ${_list(_words(missed), 'or')} you asked for.'
    else if (found.isNotEmpty)
      'It has the ${_list(_words(found))} you asked for'
          '${missed.isEmpty ? '' : ', but not the ${_list(_words(missed), 'or')}'}.',
    if (answers.isFirstTimer && trek.beginnerFriendly) 'Marked for beginners, with a guide.',
  ].join(' ');
}

/// What became of the wishes that no match can keep: treks that could have,
/// and what stands in their way. Null when access is not the reason.
({Set<Wish> wishes, String text})? heldBack(
  List<Trek> treks,
  MatchAnswers answers,
  List<TrekMatch> matches,
) {
  final missed = answers.wishes.difference({for (final match in matches) ...match.found});
  bool keeps(Trek trek) => offers(trek).intersection(missed).isNotEmpty;
  bool barred(Trek trek) =>
      trek.isClosed || trek.access == Access.restricted || avalancheAlert(trek, answers.month);
  final could = [
    for (final trek in treks)
      if (trek.bestMonths.contains(answers.month) &&
          trek.days <= answers.days &&
          _suits(trek, answers) &&
          keeps(trek))
        trek,
  ];
  if (could.isEmpty || !could.every(barred)) return null;
  final wishes = {for (final trek in could) ...offers(trek).intersection(missed)};
  final reasons = [
    if (could.any((t) => t.isClosed)) 'closed',
    if (could.any((t) => t.access == Access.restricted)) 'restricted',
    if (could.any((t) => !t.isClosed && avalancheAlert(t, answers.month)))
      'under an avalanche warning',
  ];
  return (
    wishes: wishes,
    text:
        '${_list([for (final trek in could) trek.name])} '
        '${could.length == 1 ? 'has' : 'have'} the ${_list(_words(wishes))} you asked for, '
        'but ${could.length == 1 ? 'it is' : 'they are'} ${_list(reasons, 'or')}.',
  );
}

/// What someone with these answers should know before they fall for it, the
/// weightiest first.
List<String> cautionsFor(
  TrekMatch match,
  MatchAnswers answers, {
  required String Function(num) height,
}) {
  final trek = match.trek;
  final night = highestNight(trek);
  return [
    if (match.fit == Fit.later)
      'Not in ${Format.month(answers.month)}. Its season starts in '
          '${Format.month(match.seasonFrom)}.',
    if (trek.days > answers.days)
      'It takes ${Format.days(trek.days)}, and you have ${Format.days(answers.days)}.',
    if (match.fit != Fit.later && avalancheAlert(trek, answers.month))
      'Its access note speaks of an avalanche alert. Read it before you plan.',
    if (answers.slept.metres < 3000 && night > 3000)
      'This would be your first night above ${height(3000)}. Plan an extra day.'
    else if (night > answers.slept.metres && night > 3000)
      'At ${height(night)}, this would be your highest night so far. Plan an extra day.'
    else if (trek.amsRisk == AmsRisk.high)
      'The risk of altitude sickness is high here. Plan an extra day.',
    if (answers.isFirstTimer && !trek.beginnerFriendly)
      'It is not marked for beginners. Check how ready you are on its page.',
    if (answers.home != Home.anywhere && homeOf(trek.region) != answers.home)
      'It starts in ${trek.district}, ${trek.state}. Add days for the way there and back.',
  ];
}

/// "Five days", to start a sentence with.
String daysInWords(int days) {
  const words = ['One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten'];
  final number = days <= words.length ? words[days - 1] : '$days';
  return '$number ${days == 1 ? 'day' : 'days'}';
}

List<String> _words(Iterable<Wish> wishes) => [for (final wish in wishes) wish.word];

/// "snow, lakes and forest"
String _list(List<String> words, [String last = 'and']) => words.length < 2
    ? words.join()
    : '${words.take(words.length - 1).join(', ')} $last ${words.last}';
