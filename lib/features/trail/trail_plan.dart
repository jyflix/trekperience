import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/live/daylight.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// The trek someone chose by hand on the trail tab. Kept apart from the screen,
/// so that it is still there after a look at another tab or a finished walk.
///
/// It is theirs alone, and it gives way on every new morning of their own trip:
/// then the day ahead is what this tab is for.
final chosenTrekProvider = NotifierProvider<ChosenTrek, String?>(ChosenTrek.new);

class ChosenTrek extends Notifier<String?> {
  @override
  String? build() {
    ref
      ..watch(currentUserProvider.select((user) => user?.id))
      ..watch(ownOfferProvider.select((own) => own?.dayNumber));
    return null;
  }

  void choose(String? trekId) => state = trekId;
}

/// What the trail tab offers before a walk has started.
class TrailOffer {
  const TrailOffer({required this.trek, this.batch, this.dayNumber, this.daysToGo});

  final Trek trek;

  /// Set when this is a trip of theirs and not just a trek they picked.
  final Batch? batch;

  /// Which day of their batch it is today.
  final int? dayNumber;

  /// Until their batch starts. Null once it has.
  final int? daysToGo;

  /// The mountain is still days away, so the sofa is the place to walk it.
  bool get isAhead => (daysToGo ?? 0) > 0;

  /// Somebody has to say that they may go. Not on the day of their own batch:
  /// whoever runs it has seen to that.
  bool get needsLeave => trek.access == Access.restricted && (batch == null || isAhead);

  TrekDay? get today => dayNumber == null ? null : trek.itinerary.elementAtOrNull(dayNumber! - 1);

  /// Where today's stage begins, in km from the trailhead.
  double get startKm => startKmOf(trek, dayNumber ?? 1);
}

/// What could be walked today: the trek picked by hand, else their own trip.
/// Null when there is neither.
final trailOfferProvider = Provider<TrailOffer?>((ref) {
  final own = ref.watch(ownOfferProvider);
  final chosen = ref.watch(chosenTrekProvider);
  // Their own trek picked by hand is still their trip, with its days.
  if (chosen != null && chosen != own?.trek.id) {
    if (ref.watch(trekByIdProvider(chosen)) case final trek?) return TrailOffer(trek: trek);
  }
  return own;
});

/// The batch they are out with, else the trip they are waiting for.
final ownOfferProvider = Provider<TrailOffer?>((ref) {
  final today = ref.watch(todayProvider);
  TrailOffer of(Batch batch, Trek trek) {
    final away = today.daysUntil(batch.start);
    return TrailOffer(
      trek: trek,
      batch: batch,
      dayNumber: batch.dayNumberOn(today),
      daysToGo: away > 0 ? away : null,
    );
  }

  final leading = ref.watch(onTrailBatchProvider);
  if (leading != null) {
    if (ref.watch(trekByIdProvider(leading.trekId)) case final trek?) return of(leading, trek);
  }
  final trip = ref.watch(nextTripProvider);
  return trip == null ? null : of(trip.batch, trip.trek);
});

/// How far along the route the [day]th day of the itinerary sets off.
double startKmOf(Trek trek, int day) => math.min(
  trek.itinerary.take(math.max(0, day - 1)).fold(0.0, (sum, d) => sum + d.km),
  trek.routeKm,
);

/// One day on foot: a stretch of the route between two nights.
typedef Stage = ({int number, double fromKm, double toKm, TrekDay? day});

/// The days of [trek] that are walked, along the route as it is drawn. Drives
/// and rest days are not stages, and neither is a way back that the route
/// leaves out. They are the same days a simulated walk plays.
List<Stage> stagesOf(Trek trek) {
  final stages = <Stage>[];
  var from = 0.0, walked = 0.0;
  for (final day in trek.itinerary) {
    if (day.km <= 0) continue;
    walked += day.km;
    final isLast = walked >= trek.routeKm - .5;
    final to = isLast ? trek.routeKm : walked;
    stages.add((number: stages.length + 1, fromKm: from, toKm: to, day: day));
    from = to;
    if (isLast) break;
  }
  return stages.isEmpty ? [(number: 1, fromKm: 0, toKm: trek.routeKm, day: null)] : stages;
}

/// The stage someone is on. A simulated walk says which; on a real one it
/// follows from where they are.
Stage stageOf(Trek trek, LiveTrek live) {
  final stages = stagesOf(trek);
  if (live.simulated) return stages[(live.day - 1).clamp(0, stages.length - 1)];
  final along = live.alongOf(trek);
  return stages.firstWhere((stage) => along < stage.toKm - .01, orElse: () => stages.last);
}

/// How much of [stage] is behind them, 0 to 1.
double stageProgress(Stage stage, double along) => stage.toKm <= stage.fromKm
    ? 1
    : ((along - stage.fromKm) / (stage.toKm - stage.fromKm)).clamp(0.0, 1.0);

/// Hours since the first midnight of the walk. Unlike the hour of day it only
/// ever grows, so the light can glide through a night without running
/// backwards at twelve.
double hoursSinceStart(LiveTrek live, DateTime now) {
  final hour = live.hour;
  if (hour == null) return now.hour + now.minute / 60;
  final pastMidnight = live.isNight && hour < 12;
  return (live.day - 1 + (pastMidnight ? 1 : 0)) * 24 + hour;
}

/// How far it is to a place, up and along, for someone at [fromKm].
({double km, int upM, Duration time}) wayTo(Trek trek, double fromKm, Waypoint to) {
  final km = math.max(0.0, to.km - fromKm);
  final steps = math.max(1, (km / .2).ceil());
  var up = 0.0, height = trek.altitudeAt(fromKm);
  for (var i = 1; i <= steps; i++) {
    final next = trek.altitudeAt(fromKm + km * i / steps);
    up += math.max(0, next - height);
    height = next;
  }
  return (km: km, upM: up.round(), time: trek.walkingTime(fromKm, to.km));
}

/// "Sankri", where the route data says "Sankri (return)": people arrive at a
/// place, not at a return.
String placeName(Waypoint place) =>
    place.name.replaceFirst(RegExp(r'\s*\((return|after .*)\)$'), '');

/// The places to sleep along [trek]: its camps and villages, and wherever a day
/// of its itinerary ends, which may be beside a lake.
List<Waypoint> bedsOf(Trek trek) {
  final ends = [for (final stage in stagesOf(trek)) stage.toKm];
  return [
    for (final place in trek.waypoints)
      if (place.kind == WaypointKind.camp ||
          place.kind == WaypointKind.village ||
          ends.any((km) => (km - place.km).abs() < .15))
        place,
  ];
}

/// [Daylight.of], aiming for the next of [bedsOf] and not only for camps and
/// villages.
Daylight daylightOf(LiveTrek live, Trek trek, DateTime now) {
  final light = Daylight.of(live, trek, now);
  final along = live.alongOf(trek);
  final bed = bedsOf(trek).where((place) => place.km > along + .05).firstOrNull;
  if (bed == null || bed == light.towards) return light;
  return Daylight(
    sun: light.sun,
    left: light.left,
    needed: trek.walkingTime(along, bed.km),
    towards: bed,
    turnBackBy: light.turnBackBy,
    turnFor: light.turnFor,
    outBy: light.outBy,
  );
}

/// What the light means for the rest of the day, in plain words.
class DaylightWords {
  const DaylightWords(this.headline, this.detail, {this.isLate = false});

  factory DaylightWords.of(LiveTrek live, Trek trek, Daylight light, DateTime now) {
    final sunset = Format.time(light.sun.sunset);
    final sunrise = Format.time(light.sun.sunrise);
    final name = light.towards == null ? null : placeName(light.towards!);
    final closes = light.outBy == null
        ? null
        : 'Everybody has to be out by ${Format.time(light.outBy!)}.';

    if (light.turnBackBy case final turn?) {
      // The hour of a simulated walk races, so there it moves in half hours.
      final by = Format.time(roundedTime(turn, live.simulated ? 30 : 5));
      return light.spare.isNegative || light.isDark || !turn.isAfter(_hourOf(live, now))
          ? DaylightWords('Time to turn round', switch (light.turnFor) {
              TurnFor.dark =>
                'To be back an hour before dark you had to turn by $by. Sunset is at $sunset.',
              TurnFor.closing => 'To be back in time you had to turn by $by. $closes',
              TurnFor.ownHour => ['On this trek everybody turns by $by.', ?closes].join(' '),
            }, isLate: true)
          : DaylightWords('Turn round by $by', switch (light.turnFor) {
              TurnFor.dark =>
                'Wherever you are. It gets you back an hour before sunset at $sunset.',
              TurnFor.closing => 'Wherever you are. $closes',
              TurnFor.ownHour => [
                'Wherever you are. It is the hour for this trek.',
                ?closes,
              ].join(' '),
            });
    }
    if (_campHere(live, trek) case final camp?) {
      return DaylightWords(
        live.isNight ? 'Night at ${placeName(camp)}' : 'You are at ${placeName(camp)}',
        light.isDark || live.isNight ? 'Sunrise at $sunrise.' : 'Sunset is at $sunset.',
      );
    }
    if (name == null) return DaylightWords('You are there', 'Sunset is at $sunset.');
    final walk = Format.duration(roundedSpan(light.needed));
    if (light.isDark) {
      return DaylightWords('It is dark', '$name is about $walk away.', isLate: true);
    }
    if (live.simulated) {
      return light.spare.isNegative
          ? DaylightWords('Dark before $name', 'Sunset is at $sunset.', isLate: true)
          : DaylightWords('$name before dark', 'Sunset is at $sunset.');
    }
    final arrive = Format.time(roundedTime(now.add(light.needed), 5));
    if (closes != null) {
      return DaylightWords(
        '$name by about $arrive',
        closes,
        isLate: now.add(light.needed).isAfter(light.outBy!),
      );
    }
    if (light.spare.isNegative) {
      return DaylightWords(
        'Dark before $name',
        'Sunset is at $sunset. At this pace you get there at about $arrive.',
        isLate: true,
      );
    }
    final spare = Format.duration(roundedSpan(light.spare));
    return DaylightWords(
      '$name by about $arrive',
      light.spare < const Duration(hours: 1)
          ? 'Only $spare of light to spare. Sunset is at $sunset.'
          : 'Sunset is at $sunset, so you have $spare in hand.',
    );
  }

  final String headline;
  final String detail;

  /// The light runs out before the walk does.
  final bool isLate;

  static DateTime _hourOf(LiveTrek live, DateTime now) {
    final hour = live.hour;
    return hour == null
        ? now
        : DateTime(now.year, now.month, now.day, hour.floor(), (hour % 1 * 60).floor());
  }

  /// The camp or village they are at. Distance walked is only roughly distance
  /// along the route, so a few hundred metres either way still count.
  static Waypoint? _campHere(LiveTrek live, Trek trek) {
    final along = live.alongOf(trek);
    final near = live.simulated ? .02 : .3;
    return along < .5
        ? null
        : bedsOf(trek).where((bed) => (bed.km - along).abs() < near).firstOrNull;
  }
}

/// [time] to the nearest [minutes]. Estimates should not pretend to the minute.
DateTime roundedTime(DateTime time, int minutes) {
  final past = time.hour * 60 + time.minute;
  return DateTime(time.year, time.month, time.day, 0, (past / minutes).round() * minutes);
}

/// [span] to the nearest five minutes, and never nothing.
Duration roundedSpan(Duration span) =>
    Duration(minutes: math.max(5, (span.inMinutes / 5).round() * 5));
