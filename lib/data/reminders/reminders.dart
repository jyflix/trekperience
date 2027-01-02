import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import '../store/batches.dart';
import '../store/bookings.dart';
import '../store/clock.dart';
import '../store/settings.dart';
import '../store/treks.dart';
import '../store/users.dart';

/// Something the phone says by itself, with the app closed.
@immutable
class Reminder {
  const Reminder({required this.at, required this.title, required this.body, required this.route});

  final DateTime at;
  final String title;
  final String body;

  /// Where a tap on it leads.
  final String route;

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.at == at &&
      other.title == title &&
      other.body == body &&
      other.route == route;

  @override
  int get hashCode => Object.hash(at, title, body, route);

  @override
  String toString() => '$at $title: $body ($route)';
}

/// What is still to be said to whoever is signed in, soonest first. Empty until
/// they have asked to be reminded.
final remindersProvider = Provider<List<Reminder>>((ref) {
  if (!ref.watch(settingsProvider.select((settings) => settings.reminders))) return const [];
  // Worked out again on a new day, or what is over would be put up once more.
  ref.watch(todayProvider);
  final now = ref.watch(clockProvider)();
  final me = ref.watch(currentUserProvider.select((user) => user?.id));

  final all = [
    for (final trip in ref.watch(myTripsProvider))
      if (!trip.booking.isCancelled && !trip.batch.isOver) ...[
        if (trip.bookerGoes) _aWeekBefore(trip),
        _theEveningBefore(trip),
      ],
    // Organisers have these batches as well, but somebody else leads them.
    for (final batch in ref.watch(myBatchesProvider))
      if (batch.leaderId == me && !batch.isOver)
        if (ref.watch(trekByIdProvider(batch.trekId)) case final trek?)
          _beforeLeading(trek, batch, ref.watch(headsProvider(batch.id)) + batch.offlineSeats),
  ];
  return [
    for (final reminder in all)
      if (reminder.at.isAfter(now)) reminder,
  ]..sort((a, b) => a.at.compareTo(b.at));
});

/// After work, with the evening left to act on it.
DateTime _eveningBefore(Batch batch, int days) {
  final day = batch.start.plusDays(-days);
  return DateTime(day.year, day.month, day.day, 18, 30);
}

Reminder _aWeekBefore(Trip trip) => Reminder(
  at: _eveningBefore(trip.batch, 7),
  title: '${trip.trek.name} in a week',
  body:
      _askFirst(trip.trek) ??
      'Look through your rucksack and papers while there is time to get what is missing.',
  route: Routes.packing(trip.trek.id),
);

Reminder _theEveningBefore(Trip trip) => Reminder(
  at: _eveningBefore(trip.batch, 1),
  title: '${trip.trek.name} starts tomorrow',
  body:
      _askFirst(trip.trek) ??
      '${trip.bookerGoes ? 'Be' : 'The people you booked for have to be'} at '
          '${trip.batch.meetingPoint} by ${Format.time(trip.batch.reportsAt)}. '
          '${trip.bookerGoes ? 'Your' : 'The'} boarding pass works without a signal.',
  route: Routes.pass(trip.booking.id),
);

Reminder _beforeLeading(Trek trek, Batch batch, int heads) => Reminder(
  at: _eveningBefore(batch, 1),
  title: 'You lead ${trek.name} tomorrow',
  body:
      _askFirst(trek) ??
      '${Format.plural(heads, 'person', 'people')}, ${batch.meetingPoint} at ${Format.time(batch.reportsAt)}. '
          'Read their health notes tonight.',
  route: Routes.roster,
);

/// Comes before anything else: nobody should pack or travel for a trek that may
/// not be walked.
String? _askFirst(Trek trek) => switch (trek.access) {
  Access.restricted || Access.closed =>
    'It was ${trek.access == Access.closed ? 'closed' : 'restricted'} when we '
        'last checked. Ask whether you can go before you travel.',
  _ => null,
};
