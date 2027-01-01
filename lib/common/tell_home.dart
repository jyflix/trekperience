import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/ui/layout.dart';
import '../core/util/format.dart';
import '../data/catalog/helplines_data.dart';
import '../data/seed/people.dart';
import '../data/store/bookings.dart';
import '../data/store/clock.dart';
import '../data/store/users.dart';
import '../data/weather/sun_times.dart';
import '../domain/domain.dart';
import 'outside.dart';

/// Leaves the plan with someone who stays behind. It is how most searches
/// start in time, and it works where a phone does not.
class TellHomeRow extends ConsumerWidget {
  /// With a [batch], the plan is that of the trip. Without one, of a walk that
  /// starts now.
  const TellHomeRow(this.trek, {this.batch, super.key});

  final Trek trek;
  final Batch? batch;

  Future<void> _tell(BuildContext context, WidgetRef ref) async {
    var start = batch?.reportsAt ?? ref.read(clockProvider)();
    if (batch == null && endsInTheDark(trek, start)) {
      final chosen = await showTrailSheet<DateTime>(
        context,
        title: 'That would end in the dark',
        builder: (context) => _DarkWarning(trek: trek, start: start),
      );
      if (chosen == null || !context.mounted) return;
      start = chosen;
    }
    final me = ref.read(currentUserProvider);
    final seats = batch == null || me == null
        ? const <Participant>[]
        : [
            for (final booking in ref.read(batchBookingsProvider(batch!.id)))
              if (booking.userId == me.id && !booking.isCancelled) ...booking.people,
          ];
    await Outside.share(
      context,
      planForHome(
        trek,
        start: start,
        now: ref.read(clockProvider)(),
        help: helplinesFor(helplines, trek.state, district: trek.district),
        walker: me,
        others: [
          for (final person in seats)
            if (!person.isSelf) person.name,
        ],
        batch: batch,
        leader: ref.read(userByIdProvider(batch?.leaderId ?? '')),
        organiser: ref.read(userByIdProvider(batch?.organiserId ?? '')),
      ),
      subject: 'Where I will be',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => TrailRow(
    icon: Icons.home_outlined,
    title: 'Tell someone at home',
    detail: 'Where you will be, and when to call for help.',
    onTap: () => _tell(context, ref),
  );
}

/// When somebody who sets out on a day walk at [start] is back. Nobody walks
/// without a stop.
DateTime _backFrom(Trek trek, DateTime start) => _halfHour(start.add(trek.hoursOnFoot * 1.25));

DateTime _sunset(Trek trek, DateTime day) => SunTimes.at(trek.base.lat, trek.base.lng, day).sunset;

/// Whether a walk of one day that starts at [start] is over only after sunset.
bool endsInTheDark(Trek trek, DateTime start) =>
    trek.days == 1 && _backFrom(trek, start).isAfter(_sunset(trek, start));

/// When to set out on [day] to be back in daylight: at six, or sooner where the
/// walk is long and the sun sets early, as it does in the Andamans.
DateTime startInTime(Trek trek, DateTime day) {
  final six = day.dateOnly.add(const Duration(hours: 6));
  var start = six;
  while (endsInTheDark(trek, start) && six.difference(start).inHours < 2) {
    start = start.subtract(const Duration(minutes: 30));
  }
  return start;
}

/// Pops the hour to start at, or nothing when they think again.
class _DarkWarning extends StatelessWidget {
  const _DarkWarning({required this.trek, required this.start});

  final Trek trek;
  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final tomorrow = startInTime(trek, start.plusDays(1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'With a few stops you would be back at ${Format.time(_backFrom(trek, start))}. '
          'The sun sets at ${Format.time(_sunset(trek, start))}.',
          style: Type.body.ink(context),
        ),
        const SizedBox(height: 20),
        SunButton(
          label: 'Plan it for tomorrow, ${Format.time(tomorrow)}',
          onPressed: () => Navigator.pop(context, tomorrow),
        ),
        const SizedBox(height: 10),
        QuietButton(label: 'Send it for today', onPressed: () => Navigator.pop(context, start)),
      ],
    );
  }
}

/// What someone at home needs to raise the alarm in time: who, where, with
/// whom, and the hour to start worrying.
///
/// On their own, people start at the trailhead, so the days count from the
/// first one on foot. Most itineraries begin with the drive there.
String planForHome(
  Trek trek, {
  required DateTime start,
  required DateTime now,
  required List<Helpline> help,
  AppUser? walker,
  List<String> others = const [],
  Batch? batch,
  AppUser? leader,
  AppUser? organiser,
}) {
  final stages = batch == null
      ? trek.itinerary.skipWhile((day) => day.km == 0).toList()
      : trek.itinerary;
  final days = batch?.days ?? stages.length;
  final last = start.plusDays(days - 1);
  final control = controlRoomFromAfar(help);

  final back = _backFrom(trek, start);
  // An hour's delay is no reason to worry.
  final worry = days == 1
      ? 'by ${_at(back.add(const Duration(hours: 3)), start)}'
      : 'by noon on ${Format.day(last.plusDays(1))}';

  return [
    if (batch != null)
      'I am going to ${trek.name} in ${trek.state}, '
          '${days == 1 ? Format.date(start) : Format.range(start, last)}, with a group.'
    else
      'I am walking ${trek.name} in ${trek.state}, ${_when(start, now, days)}.',
    if (walker != null)
      'Who: ${[_reach(walker), if (others.isNotEmpty) 'with ${others.join(', ')}'].join(', ')}',
    '',
    if (batch != null) ...[
      'We meet: ${batch.meetingPoint}, ${Format.day(start)}, ${Format.time(start)}',
      if (leader != null) 'Leader: ${_reach(leader)}',
      if (organiser != null) 'Organiser: ${_reach(organiser, organiser.company)}',
    ],
    'The walk starts at ${trek.base.name}, ${Format.altitude(trek.base.altitudeM)}:',
    'https://www.google.com/maps/search/?api=1&query=${trek.base.lat},${trek.base.lng}',
    if (trek.wayOut case final end?)
      'It ends somewhere else, at ${end.name}, ${Format.altitude(end.altitudeM)}.',
    'Highest point: ${trek.high.name}, ${Format.altitude(trek.high.altitudeM)}',
    '',
    if (days > 1) ...[
      for (final (i, day) in stages.take(days - 1).indexed)
        '${Format.day(start.plusDays(i))}: ${day.title}, night at ${Format.altitude(day.toM)}',
      '${Format.day(last)}: ${stages.length == days ? stages.last.title : 'on the way back'}',
      '',
    ] else
      'I should be back by ${_at(back, start)}.',
    'There is often no signal on the way, so do not worry if I go quiet.',
    '',
    'If you have not heard from me $worry, call '
        '${[if (batch != null) 'the organiser', if (control == null) '112' else 'one of these'].join(', then ')}'
        ' and read this message to them.',
    if (control != null) '${control.name}: ${control.number}',
    '${control == null ? '' : '112. '}It answers in the state you call from, '
        'so say that I am in ${trek.state}.',
    if ([leader, organiser].any((user) => user != null && isSampleNumber(user.phone))) ...[
      '',
      'This is a sample trip from the Trekperience demo, not a real departure.',
    ],
  ].join('\n');
}

String _when(DateTime start, DateTime now, int days) {
  final word = switch (now.dateOnly.daysUntil(start)) {
    0 => 'today',
    1 => 'tomorrow',
    _ => null,
  };
  final day = word == null ? 'on ${Format.day(start)}' : '$word (${Format.day(start)})';
  return days == 1 ? day : 'starting $day';
}

/// The time, with the day when that is no longer the one it starts on.
String _at(DateTime time, DateTime start) =>
    time.isSameDay(start) ? Format.time(time) : '${Format.time(time)} on ${Format.day(time)}';

String _reach(AppUser user, [String? company]) =>
    [user.name, ?company, if (!isSampleNumber(user.phone)) user.phone].join(', ');

/// The next full or half hour.
DateTime _halfHour(DateTime at) => DateTime(
  at.year,
  at.month,
  at.day,
  at.hour,
  at.minute,
).add(Duration(minutes: (30 - at.minute % 30) % 30));
