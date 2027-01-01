import 'package:intl/intl.dart';

import '../../domain/domain.dart';
import 'trail_day.dart';

/// A person to check, with what was measured before and now.
typedef Checkup = ({Participant person, HealthReading? before, HealthReading? now});

/// One pass through the group with the oximeter: everybody once between four in
/// the morning and four in the afternoon, and everybody once in the evening.
///
/// It is worked out from the readings themselves, so a round that is broken off
/// is simply not complete yet, on any screen.
class HealthRound {
  HealthRound._({required this.name, required this.from, required this.people});

  /// The round that is due at [now]. [group] are the people who are here,
  /// [readings] everything measured on the batch, newest first.
  factory HealthRound.at(
    DateTime now, {
    required Iterable<Participant> group,
    required List<HealthReading> readings,
  }) {
    final from = beginningAt(now);
    final name = from.hour == evening
        ? 'Evening round'
        : now.hour < 11
        ? 'Morning round'
        : 'Midday round';
    final people = <Checkup>[
      for (final person in group)
        (
          person: person,
          before: _newest(readings, person, (at) => at.isBefore(from)),
          now: _newest(readings, person, (at) => !at.isBefore(from)),
        ),
    ];
    // Whoever gave cause for worry last time comes first. The order does not
    // depend on what this round finds, or people would change places in it.
    bool worry(Checkup one) => one.before?.needsAttention ?? false;
    return HealthRound._(
      name: name,
      from: from,
      people: [...people.where(worry), ...people.where((one) => !worry(one))],
    );
  }

  static const dawn = 4, evening = 16;

  /// How long a round that was begun can still be finished once the next one is
  /// due.
  static const overtime = Duration(hours: 2);

  /// When the round that is due at [now] began. Past midnight it is still last
  /// evening's.
  static DateTime beginningAt(DateTime now) => switch (now.hour) {
    < dawn => DateTime(now.year, now.month, now.day - 1, evening),
    < evening => DateTime(now.year, now.month, now.day, dawn),
    _ => DateTime(now.year, now.month, now.day, evening),
  };

  final String name;
  final DateTime from;
  final List<Checkup> people;

  int get done => people.where((one) => one.now != null).length;

  bool get isComplete => people.isNotEmpty && done == people.length;

  bool get isEvening => from.hour == evening;

  /// The people this round has flagged, or the last one where this one has not
  /// reached them yet.
  List<Checkup> get toWatch => [
    for (final one in people)
      if ((one.now ?? one.before)?.needsAttention ?? false) one,
  ];

  static HealthReading? _newest(
    List<HealthReading> readings,
    Participant person,
    bool Function(DateTime at) inTime,
  ) {
    for (final reading in readings) {
      if (reading.participantId == person.id && inTime(reading.at)) return reading;
    }
    return null;
  }
}

/// Whether the four questions can already be called altitude sickness.
///
/// The score is made for people who have been at a height for six hours. Until
/// then the answers are kept and still flag somebody who feels bad, but the
/// screens do not put a name to it.
bool scoreCounts(DateTime now, TrailDay? day, DayTimes? times) {
  if (day == null || times == null) return true;
  // They slept here, or have a day of rest.
  if (now.isBefore(times.start)) return true;
  if (!day.walks && day.number > 1) return true;
  return now.difference(times.arrival) >= settlingIn;
}

const settlingIn = Duration(hours: 6);

/// Whether a flagged person has been looked at again since: the last two
/// readings say the same. [readings] are newest first.
bool hadSecondLook(List<HealthReading> readings, String personId) {
  final theirs = readings.where((reading) => reading.participantId == personId).take(2).toList();
  return theirs.length == 2 && theirs.every((reading) => reading.needsAttention);
}

/// Why a reading asks for a second look, in words. Empty when it does not. Until
/// the [scoreCounts] it says what was found without a name for it.
List<String> flagsOf(HealthReading reading, {bool scoreCounts = true}) => [
  if (reading.score case final score? when score.hasAms)
    scoreCounts
        ? 'A headache, and ${score.total} points in all. From 3 points with a headache it counts '
              'as altitude sickness.'
        : 'A headache, and ${score.total} points in all.'
  else if (reading.score case final score? when score.isUnwell)
    'No headache, but ${score.total} points in all. By the score that is not altitude sickness. '
        'They are unwell all the same.',
  if (reading.lowOxygen)
    'Oxygen ${reading.spo2}% is under ${HealthReading.lowOxygenAt(reading.altitudeM)}%, which is '
        'low at this height.',
  if (reading.isFarBelowOthers)
    'Oxygen ${reading.spo2}% is far below the others at this camp. Most are near '
        '${reading.others}%.',
  if (reading.hasFallen) 'Oxygen has fallen here, from ${reading.last}% to ${reading.spo2}%.',
  if (reading.fastPulse) 'Pulse ${reading.pulse} is fast for someone at rest.',
];

/// The same in a few words, for a line in a list.
String flagsInShort(HealthReading reading) => [
  if (reading.score case final score? when score.isUnwell) 'symptoms ${score.total} of 12',
  if (reading.oxygenAsks) 'oxygen ${reading.spo2}%',
  if (reading.fastPulse) 'pulse ${reading.pulse}',
].join(', ');

/// The same at the start of a line.
String flagLine(HealthReading reading) => toBeginningOfSentenceCase(flagsInShort(reading));
