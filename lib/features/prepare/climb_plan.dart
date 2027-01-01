import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/catalog/training_data.dart';
import '../../domain/domain.dart';

/// One session of the plan, with the name its tick is kept under.
@immutable
class ClimbSession {
  const ClimbSession(this.session, this.key);

  final TrainingSession session;

  /// The session's own id, made unique: the plan has two walks in week seven
  /// that share one, and ticking a Saturday must not tick the Sunday.
  final String key;
}

/// One week of training.
@immutable
class ClimbWeek {
  const ClimbWeek(this.week, this.sessions, {required this.stepsBelow});

  final TrainingWeek week;
  final List<ClimbSession> sessions;

  /// Sessions in the weeks before this one.
  final int stepsBelow;

  int get number => week.week;
  String get focus => week.focus;
  int get minutes => sessions.fold(0, (sum, s) => sum + s.session.minutes);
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
    final seen = <String, int>{};
    final weeks = <ClimbWeek>[];
    var below = 0;
    for (final week in plan) {
      final sessions = [
        for (final session in week.sessions)
          () {
            final nth = seen.update(session.id, (n) => n + 1, ifAbsent: () => 1);
            return ClimbSession(session, nth == 1 ? session.id : '${session.id}-$nth');
          }(),
      ];
      weeks.add(ClimbWeek(week, sessions, stepsBelow: below));
      below += sessions.length;
    }
    return weeks;
  }

  bool isDone(ClimbSession session) => done.contains(session.key);

  int doneIn(ClimbWeek week) => week.sessions.where(isDone).length;
  bool isFinished(ClimbWeek week) => doneIn(week) == week.sessions.length;

  late final int climbed = weeks.fold(0, (sum, week) => sum + doneIn(week));

  late final int minutes = [
    for (final week in weeks)
      for (final session in week.sessions)
        if (isDone(session)) session.session.minutes,
  ].fold(0, (a, b) => a + b);

  bool get isComplete => climbed == steps;

  /// Where on the hill they stand, in steps: in the week to do now, past
  /// whatever there is no time for.
  int get standing => isFinished(now) ? steps : now.stepsBelow + doneIn(now);

  /// Weeks until departure, a begun one counted in full. Null without a date
  /// that lies ahead.
  int? get weeksLeft => switch (daysToGo) {
    final days? when days > 0 => (days / 7).ceil(),
    _ => null,
  };

  static ClimbWeek get last => weeks.last;

  /// The weeks still to do, in order, as far as they fit before departure.
  late final List<ClimbWeek> route = () {
    final open = [
      for (final week in weeks)
        if (week != last && !isFinished(week)) week,
    ];
    final room = weeksLeft;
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
  /// is now, null without a date.
  int? get spareDays => switch (daysToGo) {
    final days? when days > 0 => math.max(0, days - 7 * route.length),
    _ => null,
  };

  /// When [week] falls, in days from today, so that the last one ends the day
  /// before departure. Null without a date, or for a week that does not fit.
  ({int from, int to})? daysOf(ClimbWeek week) {
    final at = route.indexOf(week);
    final days = daysToGo;
    if (at < 0 || days == null || days <= 0) return null;
    final from = days - 7 * (route.length - at);
    return (from: math.max(0, from), to: from + 6);
  }
}
