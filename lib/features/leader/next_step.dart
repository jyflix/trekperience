import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'health_rounds.dart';
import 'incident_words.dart';
import 'trail_day.dart';

enum StepKind {
  /// Somebody called for help and nobody has answered.
  answer,

  /// Somebody was not there at the last count.
  find,

  /// Call for help for whoever is missing.
  raise,
  checkIn,

  /// Put the batch on the trail.
  setOff,

  /// Look at a person again.
  see,
  round,
  headcount,
  walk,
  brief,

  /// Close the batch.
  finish,
  rest,
}

/// The one thing for a leader to do now.
class NextStep {
  const NextStep(this.kind, this.title, this.why, {this.action, this.route, this.orElse});

  final StepKind kind;
  final String title;
  final String why;

  /// Null when there is nothing to press.
  final String? action;

  /// Where [action] leads. Null when it does its work on the spot.
  final String? route;

  /// The other thing that can be done by now, for the days when the first one
  /// never comes to an end.
  final NextStep? orElse;
}

/// Everything the next step depends on, at one moment.
class LeaderMoment {
  const LeaderMoment({
    required this.now,
    required this.batch,
    required this.day,
    required this.times,
    required this.where,
    required this.round,
    required this.recheckedIds,
    required this.absent,
    required this.lastCount,
    required this.missing,
    required this.search,
    required this.isAnyoneUncalled,
    required this.wasCalledFor,
    required this.unanswered,
    required this.isTomorrowBriefed,
  });

  final DateTime now;
  final Batch batch;
  final TrailDay? day;
  final DayTimes? times;
  final Whereabouts? where;
  final HealthRound round;

  /// People who were flagged and have had their second look.
  final Set<String> recheckedIds;

  /// People with a seat who have not checked in.
  final int absent;
  final Headcount? lastCount;

  /// Who the last count missed and nobody has found yet.
  final List<Participant> missing;

  /// The open call about somebody who is [missing], if there is one.
  final Incident? search;

  /// Whether one of the [missing] has no call out for them.
  final bool isAnyoneUncalled;

  /// Whether there has been a call about one of the [missing], also if it is
  /// closed by now.
  final bool wasCalledFor;

  /// Calls for help on their batches that nobody has marked as seen.
  final List<Incident> unanswered;
  final bool isTomorrowBriefed;

  int get group => round.people.length;

  /// Those of the [group] who are really there.
  int get present => group - missing.length;

  bool get isLastDay => (day?.number ?? batch.days) >= batch.days;
}

/// Decides it by who needs help, then by the hour. People come first, whoever is
/// missing before whoever is unwell. In the morning that is followed by the
/// round, the count and the walk, and in camp by the count and then the round.
NextStep nextStep(LeaderMoment m) {
  final now = m.now, batch = m.batch;
  if (m.unanswered.isNotEmpty) {
    final call = m.unanswered.first;
    return NextStep(
      StepKind.answer,
      'Answer ${_first(call.reporterName)}',
      '${call.kind.label}, ${Format.ago(call.createdAt, now)}. Nobody has marked it as seen yet.',
      action: 'Open the call',
      route: Routes.incident(call.id),
    );
  }
  if (m.missing.isNotEmpty) return _find(m);
  if (batch.status == BatchStatus.open) {
    return now.daysUntil(batch.end) < 0 ? _neverStarted(m) : _beforeSettingOff(m);
  }

  if (now.daysUntil(batch.end) < 0) return _close(m);

  // Someone flagged gets a second look before anything else. After that the
  // day goes on, and the next round starts with them.
  final unwell = m.round.toWatch.where((one) => !m.recheckedIds.contains(one.person.id));
  if (unwell.isNotEmpty) {
    final one = unwell.first, last = (one.now ?? one.before)!;
    return NextStep(
      StepKind.see,
      'See ${_first(one.person.name)} first',
      'Flagged ${Format.ago(last.at, now)}: ${flagsInShort(last)}. Look again before the group '
          'moves on.',
      action: 'Check ${_first(one.person.name)} again',
      route: '${Routes.health(batch.id)}?person=${one.person.id}',
    );
  }
  if (m.group == 0) {
    return NextStep(
      StepKind.checkIn,
      'Check people in',
      'Nobody is on the roster yet, so there is nobody to count or to check.',
      action: 'Scan a pass',
      route: Routes.scan,
    );
  }

  final day = m.day, times = m.times, where = m.where;
  if (day == null || times == null || where == null) return _afterTheDates(m);
  return switch (where.phase) {
    WalkPhase.before => _beforeTheWalk(m, day, times),
    WalkPhase.walking => _onTheWay(m, day, where, times),
    WalkPhase.arrived => _inCamp(m, day, times),
  };
}

/// Until they are counted, whatever the hour: nothing else on the day matters as
/// much.
NextStep _find(LeaderMoment m) {
  final counted = m.lastCount!, now = m.now, call = m.search;
  final at = counted.at.isSameDay(now)
      ? 'at ${Format.time(counted.at)}'
      : 'on ${Format.day(counted.at)}, ${Format.time(counted.at)}';
  final isOver = now.daysUntil(m.batch.end) < 0;
  return NextStep(
    StepKind.find,
    'Find ${nameList([for (final person in m.missing) _first(person.name)])}',
    [
      'Not there when you counted $at.',
      if (call != null) 'A call is out. ${call.standing(now)}.',
      'Tap Found in the count as soon as you have them.',
    ].join(' '),
    action: 'Open the count',
    route: Routes.headcount(m.batch.id),
    orElse: isOver && m.wasCalledFor
        // Whoever never came back to the group must not keep it open for ever.
        ? const NextStep(StepKind.finish, '', '', action: 'Close the trek all the same')
        : call == null || m.isAnyoneUncalled
        ? const NextStep(StepKind.raise, '', '', action: 'Raise an incident')
        : NextStep(
            StepKind.answer,
            '',
            '',
            action: 'Open the call',
            route: Routes.incident(call.id),
          ),
  );
}

/// It is over and the app was never told that it began.
NextStep _neverStarted(LeaderMoment m) => NextStep(
  StepKind.finish,
  'Did you walk?',
  'This trek ended on ${Format.day(m.batch.end)} and was never marked as started. Close it, and '
      '${Format.plural(m.group, 'person gets', 'people get')} the stamp. If you did not go, ask '
      'your organiser to call it off.',
  action: 'Close the trek',
);

NextStep _beforeSettingOff(LeaderMoment m) {
  final startsToday = m.batch.dayNumberOn(m.now) != null;
  if (m.absent > 0 || !startsToday) {
    // Not everybody who books turns up, and the others cannot wait for ever.
    final isLate = startsToday && m.group > 0 && !m.now.isBefore(m.batch.reportsAt);
    return NextStep(
      StepKind.checkIn,
      startsToday ? 'Check people in' : 'Get to know the group',
      startsToday
          ? '${Format.plural(m.absent, 'person is', 'people are')} not here yet. Report time is '
                '${Format.time(m.batch.reportsAt)} at ${m.batch.meetingPoint}.'
          : 'Everyone who has booked is on the roster, with what they told us about themselves.',
      action: startsToday ? 'Scan a pass' : 'Open the roster',
      route: startsToday ? Routes.scan : Routes.roster,
      orElse: isLate
          ? NextStep(
              StepKind.setOff,
              'Start the trek',
              '',
              action: m.group == 1
                  ? 'Start with the one who is here'
                  : 'Start with the ${m.group} who are here',
            )
          : null,
    );
  }
  return NextStep(
    StepKind.setOff,
    'Everyone is here',
    'All ${m.group} are checked in. Start the trek and the health rounds and headcounts begin.',
    action: 'Start the trek',
  );
}

NextStep _beforeTheWalk(LeaderMoment m, TrailDay day, DayTimes times) {
  if (m.now.hour < HealthRound.dawn) return _sleep(times);
  if (!m.round.isComplete) return _round(m);
  final counted = m.lastCount;
  if (counted == null || counted.at.isBefore(m.round.from)) {
    return NextStep(
      StepKind.headcount,
      'Count heads before you walk',
      '${_countedLast(m)} You leave at ${Format.time(times.start)}.',
      action: 'Count ${m.group}',
      route: Routes.headcount(m.batch.id),
    );
  }
  return NextStep(
    StepKind.walk,
    'Walk at ${Format.time(times.start)}',
    '${day.plan.title}. ${Format.km(day.km)}, about ${Format.duration(day.onFoot)}.',
  );
}

/// Counting at every second halt or so: whoever is missed is not far yet.
const _countAgainAfter = Duration(hours: 2);

NextStep _onTheWay(LeaderMoment m, TrailDay day, Whereabouts where, DayTimes times) {
  final counted = m.lastCount;
  final stop = where.next ?? day.end;
  final due = times.about(stop.km);
  if (counted == null || counted.at.isBefore(m.now.subtract(_countAgainAfter))) {
    return NextStep(
      StepKind.headcount,
      'Count heads at the next stop',
      '${_countedLast(m)} ${stop.name} should come at about $due.',
      action: 'Count ${m.group}',
      route: Routes.headcount(m.batch.id),
    );
  }
  if (m.round.done == 0) return _round(m);
  return NextStep(
    StepKind.walk,
    'On to ${stop.name}',
    '${_countedLast(m)} You should be there at about $due.',
    action: 'Count again',
    route: Routes.headcount(m.batch.id),
  );
}

NextStep _inCamp(LeaderMoment m, TrailDay day, DayTimes times) {
  final counted = m.lastCount;
  // People trickle in, and on a day without walking there is no arrival.
  final since = day.walks ? times.arrival.subtract(const Duration(minutes: 30)) : m.round.from;
  if (counted == null || counted.at.isBefore(since)) {
    return NextStep(
      StepKind.headcount,
      'Is everyone in?',
      '${_countedLast(m)} ${day.end.name} was due at about ${times.about(day.km)}.',
      action: 'Count ${m.group}',
      route: Routes.headcount(m.batch.id),
    );
  }
  if (m.isLastDay) return _close(m);
  if (!m.round.isComplete) return _round(m);
  if (!m.isTomorrowBriefed) {
    return NextStep(
      StepKind.brief,
      'Brief the group for tomorrow',
      'The plan is written from the itinerary. Set the start, add your words, and it is pinned in '
          'the room.',
      action: 'Write the briefing',
      route: Routes.briefing(m.batch.id),
    );
  }
  return m.round.isEvening
      ? const NextStep(
          StepKind.rest,
          'Nothing more for today',
          'Everyone is counted and checked, and tomorrow is pinned in the room.',
        )
      : const NextStep(
          StepKind.rest,
          'Put your feet up',
          'Everyone is in, and tomorrow is pinned in the room. The evening round starts at 4:00 pm.',
        );
}

NextStep _round(LeaderMoment m) {
  final round = m.round;
  return NextStep(
    StepKind.round,
    round.name,
    round.done == 0
        ? 'Oxygen, pulse and four questions for ${Format.plural(round.people.length, 'person', 'people')}.'
        : '${round.done} of ${round.people.length} done. The rest are waiting.',
    action: round.done == 0 ? 'Start the round' : 'Go on with the round',
    route: Routes.health(m.batch.id),
  );
}

/// The itinerary has nothing for this day: nobody wrote one.
NextStep _afterTheDates(LeaderMoment m) => m.round.isComplete ? _close(m) : _round(m);

NextStep _close(LeaderMoment m) => NextStep(
  StepKind.finish,
  'Close the trek',
  'When the last one is down and accounted for. It ends the batch and stamps the passport of '
      'everyone who was here.',
  action: 'Everyone is down',
);

NextStep _sleep(DayTimes times) => NextStep(
  StepKind.rest,
  'Sleep',
  'The next health round is in the morning. You walk at ${Format.time(times.start)}.',
);

String _countedLast(LeaderMoment m) {
  final counted = m.lastCount;
  if (counted == null) return 'Nobody has been counted yet.';
  final ago = Format.ago(counted.at, m.now);
  // Whoever was missing then has been found or taken off the list: see [_find].
  return 'Last count $ago, all ${counted.here} there.';
}

String _first(String name) => name.split(' ').first;
