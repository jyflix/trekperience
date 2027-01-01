import 'dart:math' as math;

import '../wording.dart';
import 'app_user.dart';
import 'trek.dart';

typedef ReadinessPart = ({String label, int score, String hint});

/// How ready someone is for a trek, and what would help most.
///
/// Errs on the side of "not yet": a missing answer scores like a bad one, and
/// a first-timer is capped on hard treks however fit they are, because legs do
/// not tell you how someone copes with cold, exposure and altitude.
class ReadinessScore {
  const ReadinessScore({required this.score, required this.parts, required this.weeksToReady});

  factory ReadinessScore.forTrek(AppUser user, Trek trek) {
    final parts = [
      _distance(user, trek),
      _climb(user, trek),
      _altitude(user, trek),
      _habit(user),
      _stamina(user, trek),
      _experience(user, trek),
    ];
    var weighted = 0;
    for (var i = 0; i < parts.length; i++) {
      weighted += parts[i].score * _weights[i];
    }
    final score = math.min((weighted / 100).round(), _ceiling(user, trek));
    return ReadinessScore(score: score, parts: parts, weeksToReady: weeksFor(score));
  }

  /// Good to go from here up.
  static const readyAt = 80;

  /// Same order as the parts. Adds up to 100.
  static const _weights = [20, 20, 25, 10, 10, 15];

  final int score;
  final List<ReadinessPart> parts;

  /// Weeks of steady training before this is a good idea, 0 when ready.
  final int weeksToReady;

  bool get isReady => score >= readyAt;

  String get label => switch (score) {
    >= readyAt => 'Ready',
    >= 60 => 'Nearly there',
    >= 40 => 'Train first',
    _ => 'Start smaller',
  };

  /// Roughly five points a week, never promising less than a fortnight.
  static int weeksFor(int score) =>
      score >= readyAt ? 0 : ((readyAt - score) / 5).ceil().clamp(2, 12);

  static int _ceiling(AppUser user, Trek trek) => switch ((user.experience, trek.difficulty)) {
    (Experience.first, Difficulty.expert) => 60,
    (Experience.first, Difficulty.difficult) => 75,
    (Experience.few, Difficulty.expert) => 85,
    _ => 100,
  };

  static ReadinessPart _distance(AppUser user, Trek trek) {
    final longest = user.fitness.longestWalkKm;
    final hardest = _hardestDayKm(trek);
    final need = hardest.ceil();
    return (
      label: 'Distance',
      score: _share(longest, hardest),
      hint: switch (longest) {
        0 => 'Tell us your longest walk. The longest day here is $need km.',
        _ when longest >= hardest =>
          'You have already walked further than the longest day, $need km.',
        _ => 'Your longest walk is $longest km. Work up to $need km in a day.',
      },
    );
  }

  static ReadinessPart _climb(AppUser user, Trek trek) {
    final fitness = user.fitness;
    final pace = fitness.run5kMinutes;
    // A regular exerciser climbs 700-900 m a day without suffering for it.
    final comfortable =
        300 +
        100 * fitness.activeDays.clamp(0, 6) +
        (pace == null || pace > 38
            ? 0
            : pace > 32
            ? 100
            : 200);
    final hardest = _hardestClimbM(trek);
    return (
      label: 'Climb',
      score: _share(comfortable, hardest.toDouble()),
      hint: comfortable >= hardest
          ? 'The biggest climb is ${metres(hardest)} in a day, within your '
                'range.'
          : 'One day climbs ${metres(hardest)}. Train on stairs with a loaded '
                'bag.',
    );
  }

  static ReadinessPart _altitude(AppUser user, Trek trek) {
    final camp = _highestCampM(trek);
    final slept = user.fitness.highestSleptM;
    // Nights below 2,500 m rarely trouble anyone, so everyone starts there.
    final jump = camp - math.max(slept, 2500);
    return (
      label: 'Altitude',
      score: jump <= 300 ? 100 : (100 - (jump - 300) ~/ 18).clamp(0, 100),
      hint: switch (jump) {
        _ when camp == 0 => 'No nights out on this one.',
        _ when camp < 2500 => 'Every camp is below 2,500 m.',
        <= 300 => 'You are used to nights near this height.',
        _ when slept == 0 =>
          'The highest camp is at ${metres(camp)}. Climb slowly and keep a '
              'spare day.',
        _ =>
          'The highest camp is at ${metres(camp)}, your highest night is '
              '${metres(slept)}. Keep a spare day.',
      },
    );
  }

  static ReadinessPart _habit(AppUser user) {
    final days = user.fitness.activeDays;
    return (
      label: 'Routine',
      score: _share(days, 5),
      hint: days >= 5
          ? 'Five or more active days a week. Keep it up.'
          : 'Aim for five active days a week. You are at $days.',
    );
  }

  static ReadinessPart _stamina(AppUser user, Trek trek) {
    final minutes = user.fitness.run5kMinutes;
    final target = switch (trek.difficulty) {
      Difficulty.easy => 42,
      Difficulty.moderate => 36,
      Difficulty.difficult => 33,
      Difficulty.expert => 30,
    };
    return (
      label: 'Stamina',
      score: switch (minutes) {
        null => 20,
        _ when minutes <= target => 100,
        _ => (100 - 6 * (minutes - target)).clamp(0, 100),
      },
      hint: switch (minutes) {
        null => 'Time a 5 km jog. Under $target minutes is the mark here.',
        _ when minutes <= target => 'Your 5 km in $minutes minutes is enough.',
        _ => 'Bring your 5 km from $minutes down to $target minutes.',
      },
    );
  }

  static ReadinessPart _experience(AppUser user, Trek trek) {
    final score = switch ((user.experience, trek.difficulty)) {
      (_, Difficulty.easy) => 100,
      (Experience.first, Difficulty.moderate) => 60,
      (Experience.first, Difficulty.difficult) => 25,
      (Experience.first, Difficulty.expert) => 0,
      (Experience.few, Difficulty.moderate) => 100,
      (Experience.few, Difficulty.difficult) => 75,
      (Experience.few, Difficulty.expert) => 40,
      (Experience.seasoned, _) => 100,
    };
    return (
      label: 'Experience',
      score: score,
      hint: score >= 75
          ? 'You have the experience for this grade.'
          : 'Walk an easier trek first and learn how you do outdoors.',
    );
  }

  static int _share(num have, double need) =>
      need <= 0 ? 100 : (100 * have / need).round().clamp(0, 100);

  static double _hardestDayKm(Trek trek) => trek.itinerary.isEmpty
      ? trek.distanceKm / math.max(1, trek.days)
      : trek.itinerary.map((day) => day.km).reduce(math.max);

  /// Itineraries say where each day starts and ends, which hides a pass crossed
  /// in between. The route's average climb per day puts a floor under that.
  static int _hardestClimbM(Trek trek) {
    var hardest = trek.ascentM ~/ math.max(1, trek.days);
    for (final day in trek.itinerary) {
      hardest = math.max(hardest, day.toM - day.fromM);
    }
    return hardest;
  }

  static int _highestCampM(Trek trek) {
    if (trek.days < 2) return 0;
    final nights = [
      for (final day in trek.itinerary.take(trek.itinerary.length - 1)) day.toM,
      for (final waypoint in trek.waypoints)
        if (waypoint.kind == WaypointKind.camp) waypoint.altitudeM,
    ];
    return nights.isEmpty ? trek.base.altitudeM : nights.reduce(math.max);
  }
}
