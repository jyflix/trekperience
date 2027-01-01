import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/access_look.dart';
import '../../core/ui/controls.dart' show Tone;
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'trek_filter.dart';

/// At this many seats or fewer, a date is worth hurrying for.
const fewSeats = 3;

/// A date someone could still book, and how many seats it has.
typedef OpenDate = ({Batch batch, int seats});

/// Every date with a seat on it, soonest first. Empty for a trek that is
/// closed or has nothing on sale.
final openDatesProvider = Provider.family<List<OpenDate>, String>(
  (ref, trekId) => [
    for (final batch in ref.watch(openBatchesForProvider(trekId)))
      if (ref.watch(seatsLeftProvider(batch.id)) case final seats when seats > 0)
        (batch: batch, seats: seats),
  ],
);

/// The day the signed-in person leaves for a trek they have booked.
final goingProvider = Provider.family<DateTime?, String>((ref, trekId) {
  final today = ref.watch(todayProvider);
  for (final trip in ref.watch(myTripsProvider)) {
    if (trip.trek.id == trekId && trip.bookerGoes && trip.isAhead(today)) return trip.batch.start;
  }
  return null;
});

/// What to say about a trek in two or three words.
typedef TrekNote = ({String text, Tone tone});

/// The one thing to know first. Whether you may go at all, and what could hurt
/// you there when you do, come before your own booking, that before the season,
/// and only then the next date.
TrekNote trekNote(
  Trek trek, {
  required int month,
  List<OpenDate> dates = const [],
  DateTime? going,
}) {
  if (shutNote(trek) case final shut?) return shut;
  if (going != null) {
    return avalancheNote(trek, going.month) ?? (text: 'Going ${shortDay(going)}', tone: Tone.good);
  }
  if (!trek.isInSeason(month)) return (text: 'Off season', tone: Tone.plain);
  if (avalancheNote(trek, month) case final danger?) return danger;
  if (dates.isEmpty) return (text: 'In season', tone: Tone.sun);
  final next = dates.first;
  final day = shortDay(next.batch.start);
  return next.seats <= fewSeats
      ? (text: '${Format.plural(next.seats, 'seat')}, $day', tone: Tone.warn)
      : (text: 'Next $day', tone: Tone.sun);
}

/// "16 Jan", for places too small for a weekday.
String shortDay(DateTime date) => Format.range(date, date);

/// Said about a trek whatever else a screen wants to say.
TrekNote? shutNote(Trek trek) => switch (trek.access) {
  Access.closed || Access.restricted => (text: trek.access.label, tone: accessLook(trek).tone),
  _ => null,
};

/// Said when [month] has danger of avalanches on [trek].
TrekNote? avalancheNote(Trek trek, int month) =>
    avalancheAlert(trek, month) ? (text: 'Avalanche danger', tone: Tone.warn) : null;

/// The same in a sentence, where there is room for one.
String trekStatusLine(
  Trek trek, {
  required int month,
  List<OpenDate> dates = const [],
  DateTime? going,
}) {
  final season = Format.monthList(trek.bestMonths);
  if (trek.isClosed || trek.access == Access.restricted) {
    return trek.checkedOn.isEmpty
        ? trek.access.label
        : '${trek.access.label}, checked on ${Format.date(DateTime.parse(trek.checkedOn))}';
  }
  if (going != null) {
    final danger = avalancheAlert(trek, going.month) ? '. There is avalanche danger' : '';
    return 'You leave on ${Format.day(going)}$danger';
  }
  if (!trek.isInSeason(month)) return 'Out of season in ${Format.month(month)}. Best $season';
  final now = avalancheAlert(trek, month) ? 'In season, but with avalanche danger' : 'In season';
  if (dates.isEmpty) return '$now, $season. No dates on sale';
  final next = dates.first;
  return '$now. Next ${Format.day(next.batch.start)}, '
      '${Format.plural(next.seats, 'seat')} left';
}

extension TrekWords on WidgetRef {
  /// [trekNote] for the signed-in person.
  TrekNote noteOf(Trek trek, int month) => trekNote(
    trek,
    month: month,
    dates: watch(openDatesProvider(trek.id)),
    going: watch(goingProvider(trek.id)),
  );

  /// [trekStatusLine] for the signed-in person.
  String statusOf(Trek trek, int month) => trekStatusLine(
    trek,
    month: month,
    dates: watch(openDatesProvider(trek.id)),
    going: watch(goingProvider(trek.id)),
  );
}

/// Answers the filter's questions from the store, for the signed-in person.
TrekDesk trekDesk(WidgetRef ref, AppUser? me) => TrekDesk(
  datesOf: (trek) => [for (final date in ref.watch(openDatesProvider(trek.id))) date.batch.start],
  fitOf: (trek) => me == null ? 0 : ReadinessScore.forTrek(me, trek).score,
);

extension KnownFitness on AppUser {
  /// Whether they have told us anything a readiness score can go by. Without
  /// it the score only says which treks are gentle.
  bool get toldFitness =>
      experience != Experience.first ||
      fitness.activeDays > 0 ||
      fitness.longestWalkKm > 0 ||
      fitness.highestSleptM > 0 ||
      fitness.run5kMinutes != null;
}
