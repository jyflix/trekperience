import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui/layout.dart';
import '../core/util/format.dart';
import '../data/catalog/helplines_data.dart';
import '../data/seed/people.dart';
import '../data/store/clock.dart';
import '../data/store/users.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) => TrailRow(
    icon: Icons.home_outlined,
    title: 'Tell someone at home',
    detail: 'Where you will be, and when to call for help.',
    onTap: () => Outside.share(
      context,
      planForHome(
        trek,
        start: batch?.reportsAt ?? ref.read(clockProvider)(),
        help: helplinesFor(helplines, trek.state, district: trek.district),
        batch: batch,
        leader: ref.read(userByIdProvider(batch?.leaderId ?? '')),
        organiser: ref.read(userByIdProvider(batch?.organiserId ?? '')),
      ),
      subject: 'Where I will be',
    ),
  );
}

/// What someone at home needs to raise the alarm in time: where, with whom,
/// and the hour to start worrying.
String planForHome(
  Trek trek, {
  required DateTime start,
  required List<Helpline> help,
  Batch? batch,
  AppUser? leader,
  AppUser? organiser,
}) {
  final days = batch?.days ?? trek.days;
  final last = start.plusDays(days - 1);
  final control = help.where((line) => line.district != null).firstOrNull;

  // Nobody walks without a stop, and an hour's delay is no reason to worry.
  final back = _halfHour(start.add(trek.hoursOnFoot * 1.25));
  final worry = days == 1
      ? 'by ${Format.time(back.add(const Duration(hours: 3)))}'
      : 'by noon on ${Format.day(last.plusDays(1))}';

  return [
    if (batch != null)
      'I am going to ${trek.name} in ${trek.state}, '
          '${days == 1 ? Format.date(start) : Format.range(start, last)}, with a group.'
    else
      'I am walking ${trek.name} in ${trek.state}${days == 1 ? '' : ', starting'} today '
          '(${Format.day(start)}).',
    '',
    if (batch != null) ...[
      'We meet: ${batch.meetingPoint}, ${Format.day(start)}, ${Format.time(start)}',
      if (leader != null) 'Leader: ${_reach(leader)}',
      if (organiser != null) 'Organiser: ${_reach(organiser, organiser.company)}',
    ],
    'The walk starts at ${trek.base.name}, ${Format.altitude(trek.base.altitudeM)}:',
    'https://www.google.com/maps/search/?api=1&query=${trek.base.lat},${trek.base.lng}',
    'Highest point: ${trek.high.name}, ${Format.altitude(trek.high.altitudeM)}',
    '',
    if (days > 1) ...[
      for (final (i, day) in trek.itinerary.take(days - 1).indexed)
        '${Format.day(start.plusDays(i))}: ${day.title}, night at ${Format.altitude(day.toM)}',
      '${Format.day(last)}: on the way back',
      '',
    ] else
      'I should be back by ${Format.time(back)}.',
    'There is often no signal on the way, so do not worry if I go quiet.',
    '',
    'If you have not heard from me $worry, call '
        '${batch == null ? '112' : 'the organiser, then 112,'} and read this message to them.',
    if (control != null) '${control.name}: ${control.numbers.first}',
    if ([leader, organiser].any((user) => user != null && isSampleNumber(user.phone))) ...[
      '',
      'This is a sample trip from the Trekperience demo, not a real departure.',
    ],
  ].join('\n');
}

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
