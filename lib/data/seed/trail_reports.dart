import '../../domain/domain.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';

/// Samples of what a report looks like, newest first. Only for treks in season,
/// plus word from the check post where one would be if it were not closed.
///
/// They stand on the pages of real places, so each of them is marked as a
/// sample and none is vouched for by a leader.
List<TrailReport> seedTrailReports(Moments when, List<Trek> treks) {
  final month = when.now.month;
  final open = treks.where((trek) => trek.isBeingWalked);
  final inSeason = open.where((trek) => trek.isInSeason(month));
  final closed = treks.where((trek) => trek.isClosed && trek.isInSeason(month));
  final reports = <TrailReport>[
    for (final (index, trek) in closed.take(_closedLines.length).indexed)
      TrailReport(
        id: 'tr-closed-${trek.id}',
        trekId: trek.id,
        authorId: trek.region == TrekRegion.ladakh ? Cast.tsering : Cast.farooq,
        condition: TrailCondition.closed,
        text: trek.fill(_closedLines[index]),
        at: when.at(2 + 3 * index, 16, 20),
        isSample: true,
      ),
  ];

  // Whatever was said last goes to the bottom of the pile.
  final deck = Dice('trail reports').some(_lines, _lines.length);
  for (final (index, trek) in (inSeason.isEmpty ? open : inSeason).take(12).indexed) {
    final around = PackingList.conditionsFor(trek, month);
    final line = deck
        .where((line) => line.fits(trek, around, month) && trek.suits(line.text))
        .firstOrNull;
    if (line == null) continue;
    deck
      ..remove(line)
      ..add(line);
    reports.add(_report(when, index, trek, line));
  }
  return reports..sort((a, b) => b.at.compareTo(a.at));
}

TrailReport _report(Moments when, int index, Trek trek, _Line line) {
  final dice = Dice('report ${trek.id}');
  return TrailReport(
    id: 'tr-${trek.id}',
    trekId: trek.id,
    authorId: index.isEven
        ? dice.pick(const [Cast.bikram, Cast.pema, Cast.sayali, Cast.arjun])
        : dice.pick(const [Cast.divya, Cast.joel, Cast.arnab, Cast.zara]),
    condition: line.condition,
    text: trek.fill(line.text),
    at: when.at(index ~/ 2, index.isEven ? 16 : 9, dice.between(0, 55)),
    confirmedBy: dice.some(const [
      Cast.sneha,
      Cast.omkar,
      Cast.ritika,
      Cast.nikhil,
      Cast.tsering,
    ], dice.between(0, 3)).toSet(),
    isSample: true,
  );
}

const _closedLines = [
  'Asked at the check post near {base}. Trekkers are not being let through, and '
      'nobody could give me a date.',
  'Two groups were turned back at {base} this morning. It is not about papers: '
      'the route is shut.',
];

typedef _Line = ({
  TrailCondition condition,
  String text,
  bool Function(Trek trek, Set<GearWhen> around, int month) fits,
});

bool _winter(Trek trek, Set<GearWhen> around, int month) =>
    around.contains(GearWhen.snow) && (month >= 11 || month <= 3);

/// Snow that is left over, high up, when everything below has melted.
bool _oldSnow(Trek trek, Set<GearWhen> around, int month) =>
    around.contains(GearWhen.snow) && !_winter(trek, around, month);

bool _rains(Trek trek, Set<GearWhen> around, int month) =>
    around.contains(GearWhen.monsoon) && !around.contains(GearWhen.snow);

bool _dry(Trek trek, Set<GearWhen> around, int month) =>
    !around.contains(GearWhen.monsoon) && !around.contains(GearWhen.snow);

final List<_Line> _lines = [
  // Winter
  (
    condition: TrailCondition.snow,
    text: 'Firm snow from {camp} upwards. Microspikes on before ten in the morning.',
    fits: _winter,
  ),
  (
    condition: TrailCondition.ice,
    text: 'Hard ice on the shaded bends below {high}. Two people slipped, nobody hurt.',
    fits: _winter,
  ),
  (
    condition: TrailCondition.clear,
    text: 'Path is broken and easy to follow up to {camp}. Fresh snow beyond that.',
    fits: _winter,
  ),
  (
    condition: TrailCondition.snow,
    text: 'Knee-deep in places above {top}. Wear gaiters and leave an hour earlier.',
    fits: _winter,
  ),

  // Late snow
  (
    condition: TrailCondition.snow,
    text: 'Old snow on the last slope to {high}. Cross it before the sun softens it.',
    fits: _oldSnow,
  ),
  (
    condition: TrailCondition.clear,
    text: 'Snow only in the shade below {high}. Poles are enough.',
    fits: _oldSnow,
  ),

  // The rains
  (
    condition: TrailCondition.mud,
    text: 'Deep mud for the first hour out of {base}. Gaiters help, white shoes do not.',
    fits: _rains,
  ),
  (
    condition: TrailCondition.highWater,
    text: 'The stream before {camp} is knee-deep by afternoon. Cross before noon.',
    fits: (trek, around, month) => _rains(trek, around, month) && trek.days >= 2,
  ),
  (
    condition: TrailCondition.landslide,
    text: 'Slide on the road to {base}. One lane is open, expect to wait an hour.',
    fits: (trek, around, month) =>
        _rains(trek, around, month) &&
        (trek.region.isHimalayan || trek.region == TrekRegion.northeast),
  ),
  (
    condition: TrailCondition.clear,
    text: 'Two dry days in a row. Good going up to {camp}.',
    fits: _rains,
  ),
  (
    condition: TrailCondition.mud,
    text: 'The rock steps are slimy. Both hands free, and no sandals please.',
    fits: (trek, around, month) => _rains(trek, around, month) && trek.has(WaypointKind.fort),
  ),

  // Dry ground. Nothing about water: where it can be had is in the catalogue,
  // and a made-up line might say otherwise.
  (condition: TrailCondition.clear, text: 'Dry and clear all the way to {camp}.', fits: _dry),
  (
    condition: TrailCondition.clear,
    text: 'Clear to {high}. Windy on top, so carry a shell.',
    fits: _dry,
  ),
  (
    condition: TrailCondition.clear,
    text: 'Loose stones on the steep parts below {high}. Slow on the way down.',
    fits: _dry,
  ),
  (
    condition: TrailCondition.clear,
    text: 'The grass is high and dry. Full trousers, and no smoking up here please.',
    fits: (trek, around, month) =>
        _dry(trek, around, month) && !trek.region.isHimalayan && (month >= 11 || month <= 4),
  ),
  (
    condition: TrailCondition.mud,
    text: 'Rain last night. Slippery above {base} until the sun gets to it.',
    fits: (trek, around, month) =>
        _dry(trek, around, month) &&
        (trek.region.isHimalayan || trek.region == TrekRegion.northeast) &&
        const {4, 5, 10}.contains(month),
  ),
];
