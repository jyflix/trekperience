import 'package:intl/intl.dart';

import '../../core/util/format.dart';
import '../../domain/wording.dart';
import 'trail_day.dart';

/// The times a briefing gives for one day.
typedef BriefedTimes = ({int day, DateTime start, DateTime? turnBy});

/// Tomorrow in a few lines the whole group can read on a cold screen.
///
/// The same words are read back later: the leader's own screens take the start
/// and the turn-round time from the note in the room, so there is only one plan
/// and everybody sees it.
class BriefingNote {
  const BriefingNote({
    required this.day,
    required this.date,
    required this.start,
    this.turnBy,
    this.sunrise,
    this.sunset,
    this.weather,
    this.carry = const [],
    this.words = '',
  });

  final TrailDay day;
  final DateTime date;
  final DateTime start;

  /// Turn round by then, short of the day's goal. Null when it has none.
  final DateTime? turnBy;
  final DateTime? sunrise;
  final DateTime? sunset;

  /// One sentence, with where it comes from.
  final String? weather;

  /// Written as they stand in the middle of a sentence.
  final List<String> carry;

  /// Whatever the leader adds.
  final String words;

  String write() {
    final plan = day.plan;
    final heights = [
      if (day.climbM > 0) 'Up ${metres(day.climbM)}',
      if (day.dropM > 0) '${day.climbM > 0 ? 'down' : 'Down'} ${metres(day.dropM)}',
    ].join(', ');
    return [
      'Day ${plan.day}, ${DateFormat('EEEE d MMMM').format(date)}: ${plan.title}.',
      if (day.walks) ...[
        'We walk at ${Format.time(start)}.',
        '${Format.km(day.km)}, about ${Format.duration(day.onFoot)}. $heights.',
        if (day.goal case final goal?) 'On the way: ${goal.name}, ${metres(goal.altitudeM)}.',
      ] else if (plan.hours > 0)
        'We leave at ${Format.time(start)}. About ${Format.duration(_onTheRoad)} on the road.'
      else
        'No walking today. Be ready at ${Format.time(start)}.',
      if (!day.isLast) 'Tonight: ${day.end.name}, ${metres(day.end.altitudeM)}.',
      if ((turnBy, day.goal) case (final by?, final goal?))
        'If we are not at ${goal.name} by ${Format.time(by)}, we turn round.',
      if ((sunrise, sunset) case (final up?, final down?))
        'Sunrise ${Format.time(up)}, sunset ${Format.time(down)}.',
      ?weather,
      if (day.walks && day.trek.water.isNotEmpty) 'Water: ${day.trek.water}',
      if (carry.isNotEmpty) 'In your daypack: ${carry.join(', ')}.',
      if (words.trim().isNotEmpty) words.trim(),
    ].join('\n');
  }

  Duration get _onTheRoad => Duration(minutes: (day.plan.hours * 60).round());

  /// The times in a note written by [write], also after the leader has changed
  /// its words around. Null when it is some other message. [date] gives the
  /// times their day.
  static BriefedTimes? read(String text, {required DateTime date}) {
    final number = RegExp(r'^Day (\d+)\b').firstMatch(text)?.group(1);
    final start = _time(RegExp('(?:walk|leave|ready) at $_clock').firstMatch(text)?.group(1), date);
    if (number == null || start == null) return null;
    final turn = RegExp('by $_clock,? we turn').firstMatch(text)?.group(1);
    return (day: int.parse(number), start: start, turnBy: _time(turn, date));
  }

  /// [text] with other times in it, for a leader who has made its words their
  /// own and then turns the dial again.
  static String retime(String text, {required DateTime start, DateTime? turnBy}) {
    final set = text.replaceFirstMapped(
      RegExp('(walk|leave|ready) at $_clock'),
      (match) => '${match[1]} at ${Format.time(start)}',
    );
    return turnBy == null
        ? set
        : set.replaceFirstMapped(
            RegExp('by $_clock(,? we turn)'),
            (match) => 'by ${Format.time(turnBy)}${match[2]}',
          );
  }

  /// Whether [text] is a briefing at all, for whichever day.
  static bool isOne(String text) => read(text, date: DateTime(2000)) != null;

  static const _clock = r'(\d{1,2}:\d{2} [ap]m)';

  static DateTime? _time(String? text, DateTime date) {
    if (text == null) return null;
    final clock = DateFormat('h:mm a').tryParse(text.toUpperCase());
    return clock == null
        ? null
        : DateTime(date.year, date.month, date.day, clock.hour, clock.minute);
  }
}
