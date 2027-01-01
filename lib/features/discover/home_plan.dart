/// What the member's home puts first today, and in which order the rest
/// follows. No widgets, so that the order can be tested.
library;

import '../../data/store/bookings.dart';
import '../../domain/domain.dart';

/// The parts of the page under the header.
enum HomePart {
  /// Notices nobody should miss.
  alerts,

  /// The booked trek cannot be walked as things stand.
  shut,

  /// The day's walk, for someone who is out on it.
  today,

  /// Pass, room, training, permits and packing.
  prepare,

  /// The trek they have just come down from.
  back,

  /// Somewhere to go, for someone without a trip.
  find,

  /// Trips after the next one.
  later,

  /// Notices that can wait.
  notices,

  /// What people on the trails say.
  reports,
  season,
  story,
  dial,
}

/// Which parts there are, in the order that matters [today].
List<HomePart> homeParts(Trip? trip, DateTime today, {bool back = false}) {
  final shut = switch (trip?.trek.access) {
    Access.closed || Access.restricted => true,
    _ => false,
  };
  return [
    HomePart.alerts,
    if (shut) HomePart.shut,
    ...switch (trip) {
      null => [
        if (back) HomePart.back,
        HomePart.find,
        HomePart.season,
        HomePart.notices,
        HomePart.reports,
        HomePart.story,
        HomePart.dial,
      ],
      // Out there, battery and attention are short: today and what others saw.
      _ when isOnTrail(trip, today) => const [HomePart.today, HomePart.notices, HomePart.reports],
      // In the last two weeks the state of the trail beats the next idea.
      _ when trip.daysToGo(today) <= 14 => [
        HomePart.prepare,
        if (back) HomePart.back,
        HomePart.notices,
        HomePart.reports,
        HomePart.later,
        HomePart.story,
        HomePart.season,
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
        HomePart.dial,
      ],
    },
  ];
}

/// How long a trek stays news at home.
const _freshFor = 10;

/// Whether [log] is of a trek of [days] days that ended a few days ago.
bool isJustBack(TrekLog log, int days, DateTime today) =>
    log.finished &&
    log.startedAt.daysUntil(today) >= 0 &&
    log.startedAt.plusDays(days - 1).daysUntil(today) <= _freshFor;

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

String greeting(DateTime now) => switch (now.hour) {
  >= 4 && < 12 => 'Good morning',
  >= 12 && < 17 => 'Good afternoon',
  _ => 'Good evening',
};

/// The last part of "Base office, Lohajung": the place itself, which is what
/// fits on a milestone.
String placeOf(String meetingPoint) => meetingPoint.split(',').last.trim();
