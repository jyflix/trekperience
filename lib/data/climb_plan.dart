import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/domain.dart';
import 'catalog/training_data.dart';

/// One week of training.
@immutable
class ClimbWeek {
  const ClimbWeek(this.week, {required this.stepsBelow});

  final TrainingWeek week;

  /// Sessions in the weeks before this one.
  final int stepsBelow;

  List<TrainingSession> get sessions => week.sessions;
  int get number => week.week;
  String get focus => week.focus;
  int get minutes => sessions.fold(0, (sum, session) => sum + session.minutes);
}

/// The training plan against what somebody has done and when they leave.
///
/// The plan is taken in order, and its last week is for resting and packing.
/// So when time is short, the weeks in between are the ones to leave out.
@immutable
class ClimbPlan {
  ClimbPlan(this.done, {this.daysToGo});

  final Set<String> done;

  /// Null without a trip. Zero or less once it has started.
  final int? daysToGo;

  static final List<ClimbWeek> weeks = _read(trainingPlan);
  static final int steps = weeks.fold(0, (sum, week) => sum + week.sessions.length);

  static List<ClimbWeek> _read(List<TrainingWeek> plan) {
    final weeks = <ClimbWeek>[];
    var below = 0;
    for (final week in plan) {
      weeks.add(ClimbWeek(week, stepsBelow: below));
      below += week.sessions.length;
    }
    return weeks;
  }

  bool isDone(TrainingSession session) => done.contains(session.id);

  int doneIn(ClimbWeek week) => week.sessions.where(isDone).length;
  bool isFinished(ClimbWeek week) => doneIn(week) == week.sessions.length;

  late final int climbed = weeks.fold(0, (sum, week) => sum + doneIn(week));

  late final int minutes = [
    for (final week in weeks)
      for (final session in week.sessions)
        if (isDone(session)) session.minutes,
  ].fold(0, (a, b) => a + b);

  bool get isComplete => climbed == steps;

  /// All that fits before departure is done, whether or not that is the whole
  /// plan. Nobody can do more than that.
  bool get isReady => isFinished(now);

  /// Sessions still to do on [route].
  int get left => route.fold(0, (sum, week) => sum + week.sessions.length - doneIn(week));

  /// Where on the hill they stand, in steps: in the week to do now, past
  /// whatever there is no time for.
  int get standing => isFinished(now) ? steps : now.stepsBelow + doneIn(now);

  /// Whole weeks until departure, counted as the booking counts them. Null
  /// without a date that lies ahead.
  int? get weeksLeft => switch (daysToGo) {
    final days? when days > 0 => wholeWeeks(days),
    _ => null,
  };

  /// How many weeks of the plan that makes room for. A begun week is one to
  /// train in when most of it is left.
  int? get _room => switch (daysToGo) {
    final days? when days > 0 => math.max(1, (days / 7).round()),
    _ => null,
  };

  static ClimbWeek get last => weeks.last;

  /// The weeks still to do, in order, as far as they fit before departure.
  late final List<ClimbWeek> route = () {
    final open = [
      for (final week in weeks)
        if (week != last && !isFinished(week)) week,
    ];
    final room = _room;
    return [...room == null ? open : open.take(room - 1), last];
  }();

  /// The week to do now.
  ClimbWeek get now => route.first;

  bool fits(ClimbWeek week) => route.contains(week);

  /// Weeks that there is no time for any more.
  late final List<ClimbWeek> missed = [
    for (final week in weeks)
      if (!isFinished(week) && !fits(week)) week,
  ];

  /// Days until the plan has to begin for all of [route] to fit: zero when that
  /// is now or not everything fits, null without a date.
  int? get spareDays => switch (daysToGo) {
    final days? when days > 0 && missed.isNotEmpty => 0,
    final days? when days > 0 => math.max(0, days - 7 * route.length),
    _ => null,
  };

  /// When [week] falls, in days from today, so that the last one ends the day
  /// before departure. When time is short the first one begins today. Null
  /// without a date, or for a week that does not fit.
  ({int from, int to})? daysOf(ClimbWeek week) {
    final at = route.indexOf(week);
    final days = daysToGo;
    if (at < 0 || days == null || days <= 0) return null;
    final from = days - 7 * (route.length - at);
    return (from: at == 0 && missed.isNotEmpty ? 0 : math.max(0, from), to: from + 6);
  }
}
