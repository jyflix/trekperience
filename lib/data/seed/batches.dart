import 'dart:math';

import '../../domain/domain.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';

/// Every departure in the demo world.
class SeedBatches {
  const SeedBatches({
    required this.past,
    required this.onTrail,
    required this.next,
    required this.ahead,
  });

  /// Home again.
  final List<Batch> past;

  /// The one Stanzin is out with today, on its second day.
  final Batch onTrail;

  /// The next one she leads. Ananya has a seat on it.
  final Batch next;

  /// Everything else there is to book, soonest first.
  final List<Batch> ahead;

  List<Batch> get all => [...past, onTrail, next, ...ahead];
}

/// Where each organiser works.
const _beats = {
  DemoAccounts.organiser: {
    TrekRegion.garhwal,
    TrekRegion.kumaon,
    TrekRegion.himachal,
    TrekRegion.ladakh,
  },
  Cast.zoya: {TrekRegion.kashmir, TrekRegion.sikkimDarjeeling, TrekRegion.northeast},
  Cast.rohan: {
    TrekRegion.sahyadri,
    TrekRegion.westernGhats,
    TrekRegion.aravalli,
    TrekRegion.islands,
  },
};

const _crews = {
  DemoAccounts.organiser: [DemoAccounts.leader, Cast.bikram],
  Cast.zoya: [Cast.farooq, Cast.pema],
  Cast.rohan: [Cast.sayali, Cast.arjun],
};

const _daysAhead = 150;

/// [treks] are the ones people can go on: live, and not closed.
SeedBatches seedBatches(Moments when, List<Trek> treks) {
  final today = when.today;

  final trailTrek = _leadTrek(treks, today.month);
  final onTrail =
      _batch(
        trailTrek,
        today.plusDays(-1),
        Dice('on trail'),
        organiserId: DemoAccounts.organiser,
      ).copyWith(
        leaderId: DemoAccounts.leader,
        capacity: 12,
        offlineSeats: 0,
        status: BatchStatus.onTrail,
      );

  // Six to twelve days from now, but never before she is back.
  final soonest = max(6, today.daysUntil(onTrail.end) + 1);
  final nextStart = today.plusDays(min(12, soonest));
  final next = _batch(
    _leadTrek(treks, nextStart.month, besides: trailTrek.id),
    nextStart,
    Dice('next'),
    organiserId: DemoAccounts.organiser,
  ).copyWith(leaderId: DemoAccounts.leader, capacity: 14, offlineSeats: 3);

  final roster = _Roster()
    ..give(onTrail, DemoAccounts.leader)
    ..give(next, DemoAccounts.leader);
  final past = [for (final batch in _past(today, treks)) roster.staffPast(batch)];
  final ahead =
      [
          for (final trek in treks)
            if (trek.isBeingWalked) ..._ahead(trek, today),
        ]
        // Nobody sends the same trek out twice in one week.
        ..removeWhere((b) => b.trekId == next.trekId && b.start.daysUntil(next.start).abs() < 7)
        ..sort((a, b) => a.start.compareTo(b.start));
  return SeedBatches(
    past: past,
    onTrail: onTrail,
    next: next,
    ahead: [
      for (final (index, batch) in ahead.indexed)
        roster.staffAhead(
          _sellOut(batch, index),
          daysAway: today.daysUntil(batch.start),
          notBefore: next.start,
        ),
    ],
  );
}

/// The trek Stanzin leads in [month], and so the one the home screens feature.
///
/// Best is a proper Himalayan trek in its season that anyone may simply go on.
/// Short of that, one with more paperwork, then anywhere in season, then
/// anything with a second day. Among equally good ones it is not [besides]
/// again, but leaders do walk the same trail twice running in winter.
Trek _leadTrek(List<Trek> treks, int month, {String? besides}) {
  final meeras = _beats[DemoAccounts.organiser]!;
  int inOrder(Trek a, Trek b) {
    int miss(Trek trek) =>
        // Meera knows her own hills, and five days fill every screen.
        (meeras.contains(trek.region) ? 0 : 100) + (trek.days - 5).abs();
    final order = miss(a).compareTo(miss(b));
    return order != 0 ? order : a.id.compareTo(b.id);
  }

  final multiDay = [
    for (final trek in treks)
      if (trek.days >= 2 && trek.isBeingWalked) trek,
  ]..sort(inOrder);
  final inSeason = multiDay.where((trek) => trek.isInSeason(month));
  final himalayan = inSeason.where((trek) => trek.region.isHimalayan && trek.days >= 4);
  final ranked = [
    for (final access in const [Access.open, Access.seasonal, Access.permitOnly])
      ...himalayan.where((trek) => trek.access == access),
  ];
  Iterable<Trek> otherFirst(Iterable<Trek> choices) =>
      choices.where((trek) => trek.id != besides).followedBy(choices);
  return [...otherFirst(ranked), ...otherFirst(inSeason), ...multiDay, ...treks].first;
}

/// A trek's departures over the next five months, in its good months only.
List<Batch> _ahead(Trek trek, DateTime today) {
  final dice = Dice('ahead ${trek.id}');
  final isWeekend = trek.days <= 3;
  bool works(DateTime start) =>
      trek.isInSeason(start.month) && today.daysUntil(start) <= _daysAhead;

  final starts = <DateTime>{};
  for (
    var day = today.plusDays(dice.between(3, 14));
    today.daysUntil(day) <= _daysAhead;
    day = day.plusDays(isWeekend ? dice.between(13, 24) : dice.between(16, 28))
  ) {
    final start = isWeekend ? _nextSaturday(day) : day;
    if (works(start)) starts.add(start);
  }
  // A season that is nearly over can slip between those dates.
  if (starts.isEmpty) {
    starts.addAll(
      [for (var away = 3; away <= _daysAhead; away++) today.plusDays(away)].where(works).take(1),
    );
  }
  return [for (final start in starts) _batch(trek, start, dice)];
}

/// What went out over the last five months. Meera has run the most, because
/// hers is the dashboard people will open.
List<Batch> _past(DateTime today, List<Trek> treks) {
  final batches = <String, Batch>{};
  for (final (organiserId, count, every) in const [
    (DemoAccounts.organiser, 12, 14),
    (Cast.zoya, 5, 33),
    (Cast.rohan, 5, 33),
  ]) {
    final dice = Dice('past $organiserId');
    final beat = _beats[organiserId]!;
    for (var i = 0; i < count; i++) {
      final lastDay = today.plusDays(-(6 + i * every + dice.between(0, 5)));
      DateTime startOf(Trek trek) => lastDay.plusDays(1 - trek.days);
      final inSeason = [
        for (final trek in treks)
          if (trek.isInSeason(startOf(trek).month)) trek,
      ];
      final nearby = [
        for (final trek in inSeason)
          if (beat.contains(trek.region)) trek,
      ];
      if (inSeason.isEmpty) continue;
      final trek = dice.pick(nearby.isEmpty ? inSeason : nearby);
      final batch = _batch(trek, startOf(trek), dice, organiserId: organiserId);
      batches[batch.id] = batch.copyWith(
        status: BatchStatus.completed,
        capacity: dice.between(7, 9) * 2,
        offlineSeats: dice.between(2, 5),
      );
    }
  }
  return batches.values.toList();
}

Batch _batch(Trek trek, DateTime start, Dice dice, {String? organiserId}) {
  final step = trek.priceFromInr < 5000 ? 50 : 100;
  final price = trek.priceFromInr * (100 + 4 * dice.between(0, 4)) / 100;
  return Batch(
    id: 'ba-${trek.id}-${start.year}${_two(start.month)}${_two(start.day)}',
    trekId: trek.id,
    organiserId: organiserId ?? _organiserFor(trek.region),
    start: start,
    days: trek.days,
    capacity: dice.between(5, 10) * 2,
    priceInr: (price / step).ceil() * step,
    meetingPoint: 'Base office, ${trek.driveFrom ?? shortPlace(trek.base.name)}',
    reportAt: _reportAt(trek, dice),
    note: dice.pick(const [
      'Tents are shared by two. Women travelling alone share with women.',
      'Vegetarian kitchen. Tell us about allergies when you book.',
      'Bring one small padlock for the bag you leave at base.',
      '',
    ]),
  );
}

/// A long drive leaves at first light. Who arrives by air comes later.
String _reportAt(Trek trek, Dice dice) {
  if (trek.days <= 2) return '06:30';
  // Falls whether it counts or not, so that the batches after it stay as they are.
  final later = dice.pick(const ['09:00', '11:00']);
  if (trek.driveFrom == null) return later;
  return trek.itinerary.first.title.startsWith('Arrive') ? '11:00' : '06:00';
}

String _organiserFor(TrekRegion region) =>
    _beats.entries.firstWhere((entry) => entry.value.contains(region)).key;

/// Sells seats outside the app, the more the sooner it leaves. Here and there
/// one is almost full, and now and then there is nothing left.
Batch _sellOut(Batch batch, int index) {
  final dice = Dice('seats ${batch.id}');
  final sold = switch (index) {
    _ when index % 6 == 1 => batch.capacity - dice.between(1, 2),
    _ when index % 13 == 4 => batch.capacity,
    < 12 => batch.capacity * dice.between(30, 55) ~/ 100,
    < 40 => batch.capacity * dice.between(10, 35) ~/ 100,
    _ => batch.capacity * dice.between(0, 15) ~/ 100,
  };
  return batch.copyWith(offlineSeats: sold);
}

/// Hands batches to leaders the way an organiser would: to whoever is free and
/// has had the least so far.
class _Roster {
  final _diary = {for (final id in _crews.values.expand((crew) => crew)) id: <Batch>[]};
  final _seen = <String, int>{};

  void give(Batch batch, String leaderId) => _diary[leaderId]!.add(batch);

  /// A batch that ran had a leader, borrowed from another organiser if need be.
  Batch staffPast(Batch batch) =>
      _assign(batch, _crews[batch.organiserId]!) ?? _assign(batch, _diary.keys) ?? batch;

  /// Leaves batches that are far away open, and every fourth of the others:
  /// finding someone for those is what the organiser's screen is for.
  Batch staffAhead(Batch batch, {required int daysAway, required DateTime notBefore}) {
    final nth = _seen.update(batch.organiserId, (count) => count + 1, ifAbsent: () => 0);
    if (daysAway > 50 || nth % 4 == 0) return batch;
    final crew = _crews[batch.organiserId]!.where(
      // Nothing may come between Stanzin and the batch Ananya is on.
      (id) => id != DemoAccounts.leader || batch.start.isAfter(notBefore),
    );
    return _assign(batch, crew) ?? batch;
  }

  Batch? _assign(Batch batch, Iterable<String> candidates) {
    final free = [
      for (final id in candidates)
        if (!_diary[id]!.any(batch.overlaps)) id,
    ]..sort((a, b) => _diary[a]!.length.compareTo(_diary[b]!.length));
    if (free.isEmpty) return null;
    give(batch, free.first);
    return batch.copyWith(leaderId: free.first);
  }
}

DateTime _nextSaturday(DateTime day) => day.plusDays((DateTime.saturday - day.weekday) % 7);

String _two(int n) => '$n'.padLeft(2, '0');
