/// What the member's home puts first today, and in which order the rest
/// follows. No widgets, so that the order can be tested.
library;

import '../../data/store/bookings.dart';
import '../../domain/domain.dart';

/// The parts of the page under the header.
enum HomePart {
  /// Notices nobody should miss.
  alerts,

  /// The booked trek cannot be walked as things stand, or there is danger of
  /// avalanches on it.
  access,

  /// The day's walk, for someone who is out on it.
  today,

  /// Pass, room, training, permits and packing.
  prepare,

  /// The trek they have just come down from.
  back,

  /// Somewhere to go, for someone without a trip.
  find,

  /// Trips after the next one, and those of friends.
  later,

  /// Notices that can wait.
  notices,

  /// What people on the trails say.
  reports,

  /// The next days off that join up.
  weekend,
  season,
  story,
  dial,
}

/// Which parts there are, in the order that matters [today].
List<HomePart> homeParts(Trip? trip, DateTime today, {bool back = false}) {
  final out = trip != null && isOnTrail(trip, today);
  final shut = switch (trip?.trek.access) {
    Access.closed || Access.restricted => true,
    _ => false,
  };
  // Who leaves in December has to hear of avalanches in November.
  final slides =
      trip != null &&
      !shut &&
      [today.month, trip.batch.start.month].any((month) => avalancheAlert(trip.trek, month));
  return [
    HomePart.alerts,
    if (shut || (slides && !out)) HomePart.access,
    ...switch (trip) {
      null => [
        if (back) HomePart.back,
        HomePart.later,
        HomePart.find,
        HomePart.weekend,
        HomePart.season,
        HomePart.notices,
        HomePart.reports,
        HomePart.story,
        HomePart.dial,
      ],
      // Out there, battery and attention are short: today and what others saw.
      // The note was for before they went up. The button must not wait below it.
      _ when out => [
        HomePart.today,
        if (slides) HomePart.access,
        HomePart.notices,
        HomePart.reports,
      ],
      // In the last two weeks the state of the trail beats the next idea.
      _ when trip.daysToGo(today) <= 14 => [
        HomePart.prepare,
        if (back) HomePart.back,
        HomePart.notices,
        HomePart.reports,
        HomePart.later,
        HomePart.story,
        HomePart.season,
        HomePart.weekend,
        HomePart.dial,
      ],
      _ => [
        HomePart.prepare,
        if (back) HomePart.back,
        HomePart.notices,
        HomePart.later,
        HomePart.season,
        HomePart.story,
        HomePart.reports,
        HomePart.weekend,
        HomePart.dial,
      ],
    },
  ];
}

/// How long a trek stays news at home.
const _freshFor = 10;

/// The trek that ended a few days ago, null when there is none. Somebody who
/// has recorded its first day, or stands at its top, is not back yet.
Expedition? justBackFrom(Passport passport, DateTime today) {
  final done = passport.expeditions.where((expedition) => expedition.isDone).lastOrNull;
  final days = done?.trek?.days;
  if (done == null || days == null) return null;
  final end = done.start.plusDays(days - 1);
  final isOver = !done.stampedBy!.viaLive || done.isRecordedWhole || today.daysUntil(end) <= 0;
  return isOver && end.daysUntil(today) <= _freshFor ? done : null;
}

/// From the day it starts to the day it ends.
bool isOnTrail(Trip trip, DateTime today) => trip.isAhead(today) && trip.daysToGo(today) <= 0;

/// "6 days to Brahmatal", "Day 2 of 5"
String homeTitle(Trip? trip, DateTime today) {
  if (trip == null) return 'Where to next?';
  if (isOnTrail(trip, today)) {
    return 'Day ${trip.batch.dayNumberOn(today) ?? 1} of ${trip.batch.days}';
  }
  final days = trip.daysToGo(today);
  return days == 1 ? '${trip.trek.name} tomorrow' : '$days days to ${trip.trek.name}';
}

/// What has to be ready before a trip, in the order people get to it.
enum Prep {
  pass('Pass'),
  room('Batch room'),
  training('Training'),
  permits('Permits'),
  packing('Packing');

  const Prep(this.label);

  final String label;
}

/// How far along one of them is.
class PrepState {
  const PrepState(this.prep, {required this.done, required this.of});

  final Prep prep;
  final int done;
  final int of;

  bool get isDone => done >= of;
  double get share => of == 0 ? 1 : (done / of).clamp(0.0, 1.0);
}

/// Which one to do now. Fitness takes weeks, papers take days, and the bag
/// comes last. Null when everything is done.
Prep? nextPrep(List<PrepState> all, int daysToGo) {
  final order = switch (daysToGo) {
    > 21 => const [Prep.training, Prep.permits, Prep.room, Prep.packing],
    > 10 => const [Prep.permits, Prep.training, Prep.packing, Prep.room],
    _ => const [Prep.packing, Prep.permits, Prep.room, Prep.training],
  };
  for (final prep in order) {
    if (all.any((state) => state.prep == prep && !state.isDone)) return prep;
  }
  return null;
}

/// How ready someone is, 0 to 1: every part counts the same.
double readyShare(List<PrepState> all) =>
    all.isEmpty ? 0 : all.fold(0.0, (sum, state) => sum + state.share) / all.length;

/// The hour to light a scene at, so that its sun rises and sets when the real
/// one does at [lat], [lng].
double sceneHour(DateTime now, {required DateTime sunrise, required DateTime sunset}) {
  // Where the scenery engine has the sun on the horizon.
  const rise = 5.9, set = 18.3;
  final up = sunrise.hour + sunrise.minute / 60, down = sunset.hour + sunset.minute / 60;
  final hour = now.hour + now.minute / 60;
  if (hour < up) return hour / up * rise;
  if (hour < down) return rise + (hour - up) / (down - up) * (set - rise);
  return set + (hour - down) / (24 - down) * (24 - set);
}
