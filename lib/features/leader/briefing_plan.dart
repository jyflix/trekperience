import '../../core/util/format.dart';
import '../../data/gear_for.dart';
import '../../data/weather/sun_times.dart';
import '../../data/weather/weather.dart';
import '../../domain/domain.dart';
import 'leader_batches.dart';
import 'trail_day.dart';

/// Something about the times that the leader should know before they tell
/// everyone. [isGrave] when it would put people on the trail in the dark.
typedef Caution = ({String text, bool isGrave});

/// One day's times, and what follows from them.
///
/// All of it is worked out from the itinerary's own hours, so every time here
/// but the two the leader sets is an estimate and has to be shown as one.
class BriefingPlan {
  BriefingPlan({required this.day, required this.date, required this.start, DateTime? turnBy})
    : sun = SunTimes.at(day.trek.high.lat, day.trek.high.lng, date) {
    this.turnBy = day.goal == null ? null : turnBy ?? _usualTurn();
  }

  /// The plan nobody has touched yet.
  factory BriefingPlan.usual(TrailDay day, DateTime date, Batch batch) {
    if (day.number == 1) return BriefingPlan(day: day, date: date, start: batch.reportsAt);
    final usual = clockOn(date, usualStart);
    final sunset = SunTimes.at(day.trek.high.lat, day.trek.high.lng, date).sunset;
    // A long day has to begin earlier to end an hour before dark.
    final latest = _quarter(sunset.subtract(day.onFoot + _inHand), up: false);
    return BriefingPlan(
      day: day,
      date: date,
      start: day.walks && latest.isBefore(usual) && latest.isSameDay(date) ? latest : usual,
    );
  }

  final TrailDay day;
  final DateTime date;
  final DateTime start;
  final SunTimes sun;

  /// Null when the day has no top or pass to turn round before.
  late final DateTime? turnBy;

  /// Kept between the end of the walk and sunset, the same as on a trekker's own
  /// daylight clock.
  static const _inHand = Duration(hours: 1);

  /// When they should be at the day's goal, and at its end.
  DateTime? get goalAt => day.goal == null ? null : start.add(day.timeTo(day.goal!.km));
  DateTime get endAt => start.add(day.onFoot);

  /// The last moment to turn round short of the goal and be back with an hour of
  /// light. The way up is taken for the way back, which is on the safe side.
  DateTime? get latestTurn =>
      day.goal == null ? null : sun.sunset.subtract(day.timeTo(day.goal!.km) + _inHand);

  /// An hour's grace on the way up, if the light allows it.
  DateTime _usualTurn() {
    final late = _quarter(goalAt!.add(const Duration(hours: 1)), up: true);
    final latest = _quarter(latestTurn!, up: false);
    return latest.isBefore(late) && latest.isAfter(goalAt!) ? latest : late;
  }

  List<Caution> get cautions {
    if (!day.walks) return const [];
    final goal = day.goal, turn = turnBy;
    return [
      if (endAt.isAfter(sun.sunset))
        (
          text:
              'You would walk into the dark. The sun sets at ${Format.time(sun.sunset)} and '
              '${day.end.name} is about ${Format.time(_five(endAt))}.',
          isGrave: true,
        ),
      // In the last half hour there is light enough to see the path.
      if (start.isBefore(sun.sunrise.subtract(const Duration(minutes: 30))))
        (
          text:
              'You set off in the dark: the sun rises at ${Format.time(sun.sunrise)}. Everyone '
              'needs a headlamp on.',
          isGrave: false,
        ),
      if (goal != null && turn != null) ...[
        if (turn.isBefore(goalAt!))
          (
            text:
                'You should only reach ${goal.name} at about ${Format.time(_five(goalAt!))}, '
                'after you turn round.',
            isGrave: false,
          )
        else if (turn.add(day.timeTo(goal.km)).isAfter(sun.sunset))
          (text: 'Turning round that late, you could be walking back after sunset.', isGrave: true),
      ],
    ];
  }

  /// In one line, what the two times lead to.
  String get outcome {
    if (!day.walks) return 'Sunrise ${Format.time(sun.sunrise)}.';
    final goal = day.goal;
    final left = sun.sunset.difference(endAt);
    final spare = left.inMinutes < 30 ? '' : ', ${_roughly(left)} before sunset';
    return [
      if (goal != null) '${goal.name} at about ${Format.time(_five(goalAt!))}',
      '${day.end.name}${day.end.name == day.start.name ? ' again' : ''} at about '
          '${Format.time(_five(endAt))}$spare.',
    ].join(', ');
  }

  static String _roughly(Duration left) {
    final halves = (left.inMinutes / 30).floor();
    final hours = halves ~/ 2;
    return halves.isOdd
        ? (hours == 0 ? 'half an hour' : '$hours and a half hours')
        : Format.plural(hours, 'hour');
  }

  static DateTime _five(DateTime time) => _round(time, 5, (share) => share.round());

  static DateTime _quarter(DateTime time, {required bool up}) =>
      _round(time, 15, (share) => up ? share.ceil() : share.floor());

  static DateTime _round(DateTime time, int step, int Function(double share) round) {
    final minutes = round((time.hour * 60 + time.minute) / step) * step;
    return DateTime(time.year, time.month, time.day, 0, minutes);
  }
}

/// The days a batch can be briefed for at [now]: tomorrow, and today as long as
/// nobody has set off. Before the trek it is the first day. Empty on the last.
List<({TrailDay day, DateTime date})> daysToBrief(
  Trek trek,
  Batch batch,
  DateTime now, {
  required bool hasSetOff,
}) {
  ({TrailDay day, DateTime date})? on(DateTime date) {
    final number = batch.dayNumberOn(date);
    final day = number == null ? null : TrailDay.of(trek, number);
    return day == null ? null : (day: day, date: date);
  }

  if (batch.isOver) return const [];
  final today = now.dateOnly;
  if (today.daysUntil(batch.start) > 0) return [?on(batch.start)];
  return [if (!hasSetOff) ?on(today), ?on(today.plusDays(1))];
}

/// What the sky is likely to do on [date], in one sentence that says how much it
/// knows.
String weatherSentence(WeatherReport? report, DateTime date) {
  if (report == null) return 'No weather yet. Look at the sky before you leave.';
  final day = report.dayOn(date) ?? (report.isLive ? null : report.today);
  if (day == null) return 'Too early for a forecast.';
  final range = '${Format.degrees(day.minC)} to ${Format.degrees(day.maxC)} up high';
  return report.isLive
      ? 'Forecast: ${day.kind.label.toLowerCase()}, $range, ${day.rainPct}% chance of '
            '${day.maxC < 2 ? 'snow' : 'rain'}.'
      : 'No forecast. Usual for ${Format.month(date.month)}: $range, and about '
            '${(day.rainPct / 10).round()} days in 10 are wet.';
}

/// Something for the daypack, as its name stands in a sentence.
typedef Carry = ({String name, bool usual});

/// What could go into a daypack on [trek] in [month], from the packing list.
List<Carry> daypackFor(Trek trek, int month, List<GearItem> catalog) {
  final list = {for (final item in gearFor(trek, month, catalog: catalog)) item.id: item};
  return [
    for (final MapEntry(key: id, value: name) in _daypack.entries)
      if (list[id] case final item?) (name: name, usual: item.essential),
  ];
}

const headlamp = 'a headlamp';

const _daypack = {
  'bottles': '2 litres of water',
  'snacks': 'snacks',
  'rain-jacket': 'a rain jacket',
  'fleece': 'a fleece',
  'padded-jacket': 'a padded jacket',
  'cap-gloves': 'a woollen cap and gloves',
  'sun-cap': 'a sun cap',
  'dark-glasses': 'dark glasses',
  'sunglasses': 'sunglasses',
  'sunscreen': 'sunscreen',
  'headlamp': headlamp,
  'microspikes': 'microspikes',
  'gaiters': 'gaiters',
  'leech-socks': 'leech socks',
  'whistle': 'a whistle',
  'id-permits': 'photo ID and permits',
};
