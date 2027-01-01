/// Finding treks: what someone asks for, which treks answer it, in what order,
/// and what to give up when none do. Nothing in here knows about screens.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../domain/domain.dart';

/// How long someone can stay away.
enum StayBand {
  day('1 day', 1, 1),
  weekend('2–3 days', 2, 3),
  week('4–6 days', 4, 6),
  long('7 days or more', 7, 99);

  const StayBand(this.label, this.from, this.to);

  final String label;
  final int from, to;

  bool holds(Trek trek) => trek.days >= from && trek.days <= to;
}

/// How high the highest point may be, in metres. Nights below 2,500 m rarely
/// trouble anyone, and above 4,000 m everyone has to climb slowly, so the
/// bands break there.
enum HeightBand {
  low(0, 2500),
  middle(2500, 4000),
  high(4000, 9000);

  const HeightBand(this.from, this.to);

  final int from, to;

  bool holds(Trek trek) => trek.high.altitudeM >= from && trek.high.altitudeM < to;
}

/// One thing that can be asked for.
enum TrekFilter { text, month, stays, levels, heights, regions, firstTrek, withDates }

/// Everything someone asked for. Empty parts ask for nothing.
@immutable
class TrekQuery {
  const TrekQuery({
    this.text = '',
    this.month,
    this.stays = const {},
    this.levels = const {},
    this.heights = const {},
    this.regions = const {},
    this.firstTrek = false,
    this.withDates = false,
  });

  final String text;

  /// 1-12. Keeps treks that are at their best then.
  final int? month;
  final Set<StayBand> stays;
  final Set<Difficulty> levels;
  final Set<HeightBand> heights;
  final Set<TrekRegion> regions;

  /// Beginners can do it with a guide.
  final bool firstTrek;

  /// There is a date with a seat on it, in [month] when that is set.
  final bool withDates;

  /// Away on Friday night, back on Monday morning.
  static const aWeekend = {StayBand.day, StayBand.weekend};

  bool asks(TrekFilter filter) => switch (filter) {
    TrekFilter.text => text.trim().isNotEmpty,
    TrekFilter.month => month != null,
    TrekFilter.stays => stays.isNotEmpty,
    TrekFilter.levels => levels.isNotEmpty,
    TrekFilter.heights => heights.isNotEmpty,
    TrekFilter.regions => regions.isNotEmpty,
    TrekFilter.firstTrek => firstTrek,
    TrekFilter.withDates => withDates,
  };

  List<TrekFilter> get asked => [
    for (final filter in TrekFilter.values)
      if (asks(filter)) filter,
  ];

  /// How many filters are on, not counting what was typed.
  int get count => asked.where((filter) => filter != TrekFilter.text).length;

  bool get isEmpty => asked.isEmpty;

  TrekQuery without(TrekFilter filter) => TrekQuery(
    text: filter == TrekFilter.text ? '' : text,
    month: filter == TrekFilter.month ? null : month,
    stays: filter == TrekFilter.stays ? const {} : stays,
    levels: filter == TrekFilter.levels ? const {} : levels,
    heights: filter == TrekFilter.heights ? const {} : heights,
    regions: filter == TrekFilter.regions ? const {} : regions,
    firstTrek: filter != TrekFilter.firstTrek && firstTrek,
    withDates: filter != TrekFilter.withDates && withDates,
  );

  /// To take something out, use [without].
  TrekQuery copyWith({
    String? text,
    int? month,
    Set<StayBand>? stays,
    Set<Difficulty>? levels,
    Set<HeightBand>? heights,
    Set<TrekRegion>? regions,
    bool? firstTrek,
    bool? withDates,
  }) => TrekQuery(
    text: text ?? this.text,
    month: month ?? this.month,
    stays: stays ?? this.stays,
    levels: levels ?? this.levels,
    heights: heights ?? this.heights,
    regions: regions ?? this.regions,
    firstTrek: firstTrek ?? this.firstTrek,
    withDates: withDates ?? this.withDates,
  );

  @override
  bool operator ==(Object other) =>
      other is TrekQuery &&
      other.text == text &&
      other.month == month &&
      setEquals(other.stays, stays) &&
      setEquals(other.levels, levels) &&
      setEquals(other.heights, heights) &&
      setEquals(other.regions, regions) &&
      other.firstTrek == firstTrek &&
      other.withDates == withDates;

  @override
  int get hashCode => Object.hash(
    text,
    month,
    Object.hashAllUnordered(stays),
    Object.hashAllUnordered(levels),
    Object.hashAllUnordered(heights),
    Object.hashAllUnordered(regions),
    firstTrek,
    withDates,
  );
}

enum TrekSort {
  season('In season first'),
  fits('Fits me best'),
  days('Shortest first'),
  price('Lowest price first'),
  height('Highest first');

  const TrekSort(this.label);

  final String label;
}

/// What the store knows about treks that the catalogue does not.
class TrekDesk {
  const TrekDesk({required this.datesOf, required this.fitOf});

  /// Start dates that still have a seat, soonest first.
  final List<DateTime> Function(Trek trek) datesOf;

  /// How ready this person is for it, 0-100.
  final int Function(Trek trek) fitOf;
}

bool matches(Trek trek, TrekQuery query, TrekDesk desk) =>
    (query.month == null || trek.isInSeason(query.month!)) &&
    (query.stays.isEmpty || query.stays.any((band) => band.holds(trek))) &&
    (query.levels.isEmpty || query.levels.contains(trek.difficulty)) &&
    (query.heights.isEmpty || query.heights.any((band) => band.holds(trek))) &&
    (query.regions.isEmpty || query.regions.contains(trek.region)) &&
    (!query.firstTrek || trek.beginnerFriendly) &&
    (!query.withDates ||
        desk.datesOf(trek).any((date) => query.month == null || date.month == query.month)) &&
    _reads(trek, query.text);

List<Trek> findTreks(
  Iterable<Trek> treks,
  TrekQuery query,
  TrekDesk desk, {
  TrekSort sort = TrekSort.season,
  required int thisMonth,
}) {
  final found = [
    for (final trek in treks)
      if (matches(trek, query, desk)) trek,
  ];
  final month = query.month ?? thisMonth;
  int order(Trek a, Trek b) => switch (sort) {
    TrekSort.season => _seasonRank(a, month).compareTo(_seasonRank(b, month)),
    // Nobody is ready for a trek they may not walk.
    TrekSort.fits => _fit(b, desk).compareTo(_fit(a, desk)),
    TrekSort.days => a.days.compareTo(b.days),
    TrekSort.price => a.priceFromInr.compareTo(b.priceFromInr),
    TrekSort.height => b.high.altitudeM.compareTo(a.high.altitudeM),
  };
  return found..sort((a, b) {
    final first = order(a, b);
    return first != 0 ? first : a.name.compareTo(b.name);
  });
}

int _fit(Trek trek, TrekDesk desk) => trek.isClosed ? -1 : desk.fitOf(trek);

/// Open and in season, then in season but shut or held back, then whatever
/// comes into season next.
int _seasonRank(Trek trek, int month) {
  final wait = monthsToSeason(trek, month);
  if (wait > 0) return 10 + wait;
  return switch (trek.access) {
    Access.closed => 2,
    Access.restricted => 1,
    _ => 0,
  };
}

/// Whole months from [month] until the next good one, 0 when it is now.
int monthsToSeason(Trek trek, int month) {
  for (var ahead = 0; ahead < 12; ahead++) {
    if (trek.isInSeason((month - 1 + ahead) % 12 + 1)) return ahead;
  }
  return 12;
}

/// Giving up one filter, and how many treks that brings back.
typedef Loosening = ({TrekFilter drop, TrekQuery query, int count});

/// Which single filter to let go of when nothing matches: the one that brings
/// back the most. Null when it takes more than one.
Loosening? loosen(Iterable<Trek> treks, TrekQuery query, TrekDesk desk) {
  Loosening? best;
  for (final filter in query.asked) {
    final looser = query.without(filter);
    final count = treks.where((trek) => matches(trek, looser, desk)).length;
    if (count > (best?.count ?? 0)) best = (drop: filter, query: looser, count: count);
  }
  return best;
}

bool _reads(Trek trek, String text) {
  final words = foldSpelling(text).split(' ').where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) return true;
  final page = _pages[trek] ??= foldSpelling('${trek.searchText} ${trek.highlights.join(' ')}');
  if (words.every(page.contains)) return true;
  // "goecha la" for Goechala, "harki dun" for Har Ki Dun.
  return foldSpelling(trek.name).replaceAll(' ', '').contains(words.join());
}

/// Folding a trek's text on every key press would be wasteful.
final _pages = Expando<String>('search text');

/// Names from a dozen Indian languages have no single spelling in Latin
/// letters, so "Har Ki Doon", "Kedarkanta" and "Dzüko" all have to find their
/// trek. This folds the usual variants on to one another; it is for comparing,
/// never for showing.
String foldSpelling(String text) {
  var s = text.toLowerCase();
  for (final MapEntry(:key, :value) in _accents.entries) {
    s = s.replaceAll(key, value);
  }
  s = s.replaceAll(RegExp(r"[^a-z0-9\u0900-\u097F]+"), ' ').trim();
  for (final (from, to) in _sounds) {
    s = s.replaceAll(from, to);
  }
  // Pairs only: "zzzz" is no spelling of z, and should find nothing.
  return s.replaceAllMapped(RegExp(r'([a-z])\1'), (m) => m[1]!);
}

const _accents = {
  'ā': 'a', 'ī': 'i', 'ū': 'u', 'ü': 'u', 'ö': 'o', 'é': 'e', //
  'ṇ': 'n', 'ṭ': 't', 'ḍ': 'd', 'ś': 'sh', 'ṣ': 'sh',
};

const _sounds = [
  ('oo', 'u'), ('ou', 'o'), ('ee', 'i'), ('ph', 'f'), //
  ('kh', 'k'), ('gh', 'g'), ('th', 't'), ('dh', 'd'), ('bh', 'b'), ('chh', 'ch'),
  ('w', 'v'), ('y', 'i'),
];

/// The trek whose name is a slip of the thumb away from [text], for "Did you
/// mean". Null when nothing is close.
Trek? nearestName(Iterable<Trek> treks, String text) {
  final typed = foldSpelling(text).replaceAll(' ', '');
  if (typed.length < 4) return null;
  Trek? best;
  var least = math.max(1, typed.length ~/ 4) + 1;
  for (final trek in treks) {
    final name = foldSpelling(trek.name);
    for (final word in {name.replaceAll(' ', ''), ...name.split(' ')}) {
      if (word.length < 4 || (word.length - typed.length).abs() >= least) continue;
      final slips = _distance(typed, word);
      if (slips < least) {
        best = trek;
        least = slips;
      }
    }
  }
  return best;
}

/// Letters to add, drop or swap to get from [a] to [b].
int _distance(String a, String b) {
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      next[j] = math.min(
        row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        math.min(row[j], next[j - 1]) + 1,
      );
    }
    row = next;
  }
  return row.last;
}
