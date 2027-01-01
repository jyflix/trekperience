import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'climb_plan.dart';
import 'prep_road.dart';

typedef PartWords = ({String title, String days, String state});

/// What the road says, from how far someone is.
class PrepWords {
  const PrepWords(this.s);

  final PrepState s;

  String get title => switch (s.daysToGo) {
    null => 'Ready for ${s.trek.name}',
    > 1 => '${s.daysToGo} days to go',
    1 => 'Tomorrow',
    _ => 'You are off',
  };

  String get lede => switch (s.trip) {
    null => 'No date yet. This is what the weeks before it are for.',
    final trip when s.isUnderWay =>
      '${s.trek.name} began on ${Format.day(trip.batch.start)}. Go well.',
    final trip => '${s.trek.name} starts on ${Format.day(trip.batch.start)}. $_thisWeek',
  };

  /// The one thing to do this week, in a sentence.
  String get _thisWeek {
    if (s.isShut) return 'It is closed for now, so ask your organiser before you go on.';
    return switch (s.next) {
      PrepPart.train =>
        'This week, train: ${s.climb.now.focus.toLowerCase()}, '
            '${Format.plural(_sessionsLeft, 'session')} left.',
      PrepPart.permits =>
        s.permits.left == 1
            ? 'This week, sort out the ${_lower(s.permits.everyone.firstWhere((ask) => !s.permits.isDone(ask)).name)}.'
            : 'This week, sort out ${s.permits.left} permits.',
      PrepPart.pack =>
        'This week, pack: ${Format.plural(_essentialsLeft, 'essential')} still to go in.',
      PrepPart.travel => 'Everything is ready.',
    };
  }

  int get _sessionsLeft => s.climb.now.sessions.length - s.climb.doneIn(s.climb.now);
  int get _essentialsLeft => s.pack.essentials - s.pack.essentialsIn;

  /// "Forest entry permit" inside a sentence, but "ILP" stays as it is.
  static String _lower(String name) =>
      name.length > 1 && name[1] == name[1].toLowerCase() && name[1] != ' '
      ? name[0].toLowerCase() + name.substring(1)
      : name;

  PartWords of(PrepPart part) => switch (part) {
    PrepPart.train => (
      title: 'Train',
      days: _dated(0, 'From eight weeks before'),
      state: s.climb.isComplete
          ? 'All ${ClimbPlan.steps} sessions done'
          : s.climb.climbed == 0
          ? 'Not started. Week 1 is an easy one.'
          : '${s.climb.climbed} of ${ClimbPlan.steps} sessions done. '
                'Next is week ${s.climb.now.number}.',
    ),
    PrepPart.permits => (
      title: 'Permits',
      days: _dated(1, 'From three weeks before'),
      state: s.permits.standing,
    ),
    PrepPart.pack => (
      title: 'Pack',
      days: _dated(2, 'In the last ten days'),
      state: s.pack.ready
          ? 'All ${s.pack.essentials} essentials are in'
          : '${s.pack.essentialsIn} of ${s.pack.essentials} essentials are in',
    ),
    PrepPart.travel => (
      title: 'Travel',
      days: s.trip == null ? 'The day before' : 'Be there in time',
      state: switch (s.trip) {
        null => 'To ${s.trek.base.name}',
        final trip =>
          '${Format.day(trip.batch.reportsAt)}, ${Format.time(trip.batch.reportsAt)} '
              'at ${trip.batch.meetingPoint}',
      },
    ),
  };

  /// "Now, until Sat, 9 Jan", "From Sat, 9 Jan", or [loose] without a date.
  String _dated(int stretch, String loose) {
    final days = s.daysToGo;
    if (days == null) return loose;
    final part = PrepPart.values[stretch];
    if (s.isDone(part)) return 'Done';
    final from = days - PrepRoad.marks[stretch], to = days - PrepRoad.marks[stretch + 1];
    if (to <= 0) {
      return switch (part) {
        PrepPart.train when days > 0 => 'Goes on until you leave',
        PrepPart.permits => 'Still open. Ask your organiser who sees to it.',
        _ => 'Not finished',
      };
    }
    return from > 0
        ? 'From ${Format.day(s.today.plusDays(from))}'
        : 'Now, until ${Format.day(s.today.plusDays(to))}';
  }

  /// Under the trek's name at the end of the road.
  String get arrival => switch (s.trip) {
    null => '${Format.days(s.trek.days)} in ${s.trek.state}',
    final trip => Format.range(trip.batch.start, trip.batch.end),
  };

  /// What the button does.
  String get action {
    if (s.isShut) return 'Read about ${s.trek.name}';
    if (s.isUnderWay) return 'Go to the trail';
    return switch (s.next) {
      PrepPart.train => 'Train: week ${s.climb.now.number}',
      PrepPart.permits => 'Sort your permits',
      PrepPart.pack => s.pack.packed.isEmpty ? 'Start packing' : 'Go on packing',
      PrepPart.travel => s.trip == null ? 'Find a date' : 'Show the boarding pass',
    };
  }
}
