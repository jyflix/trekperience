import '../../core/util/format.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/climb_plan.dart';
import '../../domain/dates.dart';

/// How the plan and the calendar get along, said honestly.
class TrainingWords {
  const TrainingWords(this.plan, {required this.today, this.trek});

  final ClimbPlan plan;
  final DateTime today;

  /// The name of the trek there is a date for.
  final String? trek;

  int get _all => ClimbPlan.weeks.length;
  ClimbWeek get _last => ClimbPlan.last;

  String get headline {
    final left = plan.weeksLeft;
    if (plan.isComplete) return 'You are at the top';
    if (trek == null || left == null) return 'A step for every session';
    final days = plan.daysToGo!;
    return '${days < 14 ? Format.days(days) : '$left weeks'} to $trek';
  }

  String get advice {
    final left = plan.weeksLeft;
    if (plan.isComplete) {
      return trek == null
          ? 'All $_all weeks are behind you. Keep walking until there is a date.'
          : 'All $_all weeks are behind you. Rest, and go and see $trek.';
    }
    if (trek == null || left == null) {
      return '${Safety.trainingOverview} A week you miss is not lost: go on from where you '
          'stopped.';
    }
    if (plan.isReady) {
      return 'All that fits before you leave is done. Rest, and go and see $trek.';
    }
    final now = plan.now;
    final spare = plan.spareDays ?? 0;
    final soft = '${_last.focus.toLowerCase()}, for the days before you leave';
    if (left <= 1 && plan.route.length == 1) {
      return 'This is the week to ${_last.focus.toLowerCase()}. ${_gone()}'
          'Do the easy sessions of week ${_last.number}, and leave it at that.';
    }
    if (plan.missed.isEmpty) {
      final begin = spare == 0
          ? 'if you begin week ${now.number} now'
          : 'if you begin week ${now.number} by ${Format.day(today.plusDays(spare))}';
      return plan.climbed == 0
          ? 'The whole plan fits $begin. Week ${_last.number} is kept for the end: $soft.'
          : 'All that is left of the plan fits $begin.';
    }
    return 'The plan takes $_all weeks, so it will not all fit. What counts now is '
        '${_weeks([for (final week in plan.route) week.number])}: go on in order, and keep week '
        '${_last.number}, $soft.';
  }

  /// What cannot be done any more, and what to do about that.
  String? get shortfall => plan.missed.isEmpty || trek == null
      ? null
      : '${Format.capital(_weeks([for (final week in plan.missed) week.number]))} will not fit before you '
            'leave. Be honest with yourself about the test below, and talk to your leader if you '
            'are not there yet.';

  String _gone() {
    final missed = plan.missed;
    return missed.isEmpty ? '' : 'There is no time left for the weeks in between. ';
  }

  /// "9–15 Jan", or null without a date.
  String? datesOf(ClimbWeek week) => switch (plan.daysOf(week)) {
    (:final from, :final to) => Format.range(today.plusDays(from), today.plusDays(to)),
    null => null,
  };

  /// "week 2", "weeks 2 and 8", "weeks 3 to 7", "weeks 1, 2 and 8".
  static String _weeks(List<int> numbers) {
    if (numbers.length == 1) return 'week ${numbers.single}';
    final runs = <(int, int)>[];
    for (final n in numbers) {
      if (runs.isNotEmpty && runs.last.$2 == n - 1) {
        runs.last = (runs.last.$1, n);
      } else {
        runs.add((n, n));
      }
    }
    final parts = [
      for (final (a, b) in runs)
        if (b - a > 1) '$a to $b' else ...['$a', if (b > a) '$b'],
    ];
    return parts.length == 1
        ? 'weeks ${parts.single}'
        : 'weeks ${parts.take(parts.length - 1).join(', ')} and ${parts.last}';
  }
}
