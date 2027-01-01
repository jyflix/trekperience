import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'beacons.dart';
import 'desk_data.dart';
import 'person_record.dart';
import 'running_time.dart';

/// What matters about somebody right now: a call for help, a batch they are out
/// with, a paused account, a paper on the desk. Empty for most people.
class PersonBands extends ConsumerWidget {
  const PersonBands(this.user, {super.key});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final out = ref.watch(personRecordProvider(user.id)).onTrail;
    final calls = ref.watch(deskIncidentsProvider).where((i) => i.reporterId == user.id);
    final papers = ref.watch(approvalsProvider).where((a) => a.userId == user.id && a.isPending);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final call in calls) _CallBand(call),
        if (user.suspended) _PausedBand(user),
        if (out != null)
          _Band(
            icon: Icons.hiking_rounded,
            title: 'On the trail now',
            detail: [
              ref.watch(trekByIdProvider(out.trekId))?.name ?? 'A trek that is gone',
              if (out.dayNumberOn(ref.watch(todayProvider)) case final day?)
                'day $day of ${out.days}',
              if (out.leaderId == user.id) 'leading',
            ].join(', '),
            tone: Tone.good,
          ),
        for (final paper in papers)
          _Band(
            icon: Icons.fact_check_outlined,
            title: switch (paper.kind) {
              ApprovalKind.leaderRole => 'Asks to be a trek leader',
              ApprovalKind.organiserRole => 'Asks to be an organiser',
              ApprovalKind.trekListing => 'Has sent in a trek',
            },
            detail: 'Waiting in Approvals since ${Format.day(paper.submittedAt)}',
            tone: Tone.sun,
            onTap: () => context.go(Routes.approvals),
          ),
        if (calls.isNotEmpty || user.suspended || out != null || papers.isNotEmpty)
          const SizedBox(height: 8),
      ],
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({
    required this.icon,
    required this.title,
    required this.detail,
    required this.tone,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (wash, ink) = tone.of(context.palette);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        color: wash,
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, size: 22, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Type.bodyStrong.copyWith(color: context.palette.ink, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  Text(detail, style: Type.small.ink(context)),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 22, color: ink),
            ],
          ],
        ),
      ),
    );
  }
}

class _CallBand extends StatelessWidget {
  const _CallBand(this.incident);

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final color = beaconColor(incident, c);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MergeSemantics(
        child: Panel(
          color: incident.isDrill ? c.infoWash : c.dangerWash,
          padding: const EdgeInsets.fromLTRB(13, 14, 16, 14),
          onTap: () => context.push(Routes.incident(incident.id)),
          child: Row(
            children: [
              BeaconMark(incident),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SnugText(
                      '${incident.isDrill ? 'Drill: ' : ''}${incident.kind.label}',
                      lines: null,
                      style: Type.bodyStrong.copyWith(color: c.ink, height: 1.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      incident.isUnanswered
                          ? 'Not answered since ${Format.time(incident.createdAt)}'
                          : '${incident.status.label}, still open',
                      style: Type.smallStrong.tint(color),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SinceWithin(.3, incident.createdAt, style: Type.figure(24, weight: 700).tint(color)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PausedBand extends ConsumerWidget {
  const _PausedBand(this.user);

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paused = ref.watch(suspensionProvider(user.id));
    return _Band(
      icon: Icons.pause_rounded,
      title: paused == null
          ? 'Suspended'
          : 'Suspended on ${Format.date(paused.at)} by ${paused.byName}',
      detail: paused == null || paused.why.isEmpty
          ? 'They can look around, cancel their own trips and send an SOS, nothing else.'
          : 'The reason they were given: ${paused.why}',
      tone: Tone.warn,
    );
  }
}
