import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/announcement_banner.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/incidents.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'batch_turns.dart';
import 'every_minute.dart';
import 'group_hill.dart';
import 'leader_batches.dart';
import 'next_step.dart';
import 'paused_leader.dart';
import 'person_sheet.dart';
import 'today_ahead.dart';
import 'today_parts.dart';
import 'trail_day.dart';

/// A leader's day: where the group should be by now, and the one thing to do.
///
/// Out with a batch it follows the day. Between batches it looks ahead to the
/// next one, and without any it says how one comes about. While their account is
/// paused it says what is left for them to do.
class LeaderTodayScreen extends StatelessWidget {
  const LeaderTodayScreen({super.key});

  @override
  Widget build(BuildContext context) => EveryMinute(
    builder: (context, ref, now) {
      final current = ref.watch(currentBatchProvider);
      final batch = current ?? ref.watch(nextBatchProvider);
      final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId));
      if (batch == null || trek == null) return TodayQuiet(now: now);
      if (ref.watch(isPausedProvider)) return TodayPaused(batch: batch, trek: trek, now: now);
      if (current == null) return TodayAhead(batch: batch, trek: trek, now: now);
      return _OnTrail(batch: batch, trek: trek, moment: ref.moment(batch));
    },
  );
}

class _OnTrail extends ConsumerWidget {
  const _OnTrail({required this.batch, required this.trek, required this.moment});

  final Batch batch;
  final Trek trek;
  final LeaderMoment moment;

  String get _missing =>
      nameList([for (final person in moment.missing) person.name.split(' ').first]);

  /// How many of those who booked are really there, and what became of the rest.
  String get _count {
    final away = moment.absent, missing = moment.missing.length;
    if (away == 0 && missing == 0) return '';
    return '${['${moment.present} of ${moment.group + away} are with you', if (missing > 0) '$_missing ${missing == 1 ? 'is' : 'are'} missing', if (away > 0) '$away not checked in'].join(', ')}. ';
  }

  /// The same picture for somebody who cannot see it.
  String _said(TrailDay day, Whereabouts where, List<String> flagged) {
    final next = where.next, times = moment.times;
    final people = Format.plural(moment.present, 'person', 'people');
    return [
      switch (where.phase) {
        WalkPhase.before => '$people at ${day.start.name}',
        WalkPhase.walking => '$people on the way to ${day.end.name}',
        WalkPhase.arrived => '$people at ${day.end.name}',
      },
      if (moment.missing.isNotEmpty) '$_missing missing',
      if (next != null && times != null) 'next is ${next.name} at about ${times.about(next.km)}',
      if (flagged.isNotEmpty) '${nameList(flagged)} flagged',
      if (moment.absent > 0) '${moment.absent} not checked in',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = moment.now, day = moment.day, where = moment.where, times = moment.times;
    final watch = moment.round.toWatch;
    final flagged = {for (final one in watch) one.person.id};
    // Nobody knows where they are, so they do not stand on the hill.
    final missing = {for (final person in moment.missing) person.id};
    final open = [
      for (final incident in ref.watch(visibleIncidentsProvider))
        if (incident.isOpen && ref.watch(ledIdsProvider).contains(incident.batchId)) incident,
    ];
    final next = ref.watch(nextBatchProvider), toClose = ref.watch(toCloseProvider);
    final step = nextStep(moment);
    return TabPage(
      header: HillHeader(
        trek: trek,
        now: now,
        title: day == null ? trek.name : 'Day ${day.number} on ${trek.name}',
        detail: day?.plan.title ?? 'Past its last day, ${Format.date(batch.end)}',
        hill: day == null || where == null
            ? null
            : GroupHill(
                day: day,
                km: where.km,
                times: times,
                hour: now.hour + now.minute / 60,
                bare: moment.absent,
                walkers: [
                  for (final entry in ref.watch(groupProvider(batch.id)))
                    if (!missing.contains(entry.participant.id))
                      (
                        name: entry.participant.name,
                        flagged: flagged.contains(entry.participant.id),
                      ),
                ],
                label: _said(day, where, [
                  for (final one in watch) one.person.name.split(' ').first,
                ]),
                onTap: () => openRoster(context, ref, batch),
              ),
      ),
      children: Ascend.all([
        if (times != null && day != null && day.walks)
          Text('$_count${times.basis}', style: Type.small.soft(context)),
        const SizedBox(height: 20),
        NextStepBlock(step, batch),
        const SizedBox(height: 26),
        const Announcements(),
        WeatherLine(trek, now: now),
        if (watch.isNotEmpty || open.isNotEmpty) ...[
          const SectionTitle('Keep an eye on', padding: EdgeInsets.only(top: 24, bottom: 4)),
          for (final incident in open) OpenIncidentRow(incident: incident, now: now),
          for (final one in watch)
            WatchRow(one: one, now: now, onTap: () => showPerson(context, batch.id, one.person.id)),
        ],
        if (toClose.isNotEmpty) ...[
          const SectionTitle('Still to close', padding: EdgeInsets.only(top: 24, bottom: 4)),
          for (final old in toClose)
            ComingBatch(batch: old, now: now, onTap: () => askToClose(context, old)),
        ],
        if (next != null) ...[
          const SectionTitle('Your next batch', padding: EdgeInsets.only(top: 24, bottom: 4)),
          ComingBatch(batch: next, now: now),
          for (final gap in ref.watch(batchGapsProvider(next.id)))
            Padding(
              padding: const EdgeInsets.only(left: 60, bottom: 6),
              child: Text(gap, style: Type.small.soft(context)),
            ),
        ],
      ]),
    );
  }
}
