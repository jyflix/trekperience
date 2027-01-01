import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart' show nameList;
import 'incident_moves.dart';
import 'incident_words.dart';
import 'protocols.dart';

/// The first name of whoever an incident is about, for a flag on the hill.
String whoShort(WidgetRef ref, Incident incident) {
  final about = ref.watch(aboutProvider(incident.id));
  final name = about.isEmpty ? incident.reporterName : about.first.participant.name;
  return about.length > 1 ? '${name.split(' ').first} +${about.length - 1}' : name.split(' ').first;
}

/// Something that is still going on: what, who, where, for how long, and how far
/// it has come. One nobody has answered can be answered from here.
class OpenIncident extends ConsumerWidget {
  const OpenIncident(this.incident, {required this.now, super.key});

  final Incident incident;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final color = incident.color(c);
    final standing = ref.watch(standingProvider(incident.id));
    final about = ref.watch(aboutProvider(incident.id));
    final trek = incident.trekId == null ? null : ref.watch(trekByIdProvider(incident.trekId!));
    final canAnswer = incident.isWaiting && standing.canMove && !standing.isCaller;
    final minutes = now.difference(incident.createdAt);
    return AnimatedContainer(
      duration: Motion.settle,
      decoration: BoxDecoration(
        color: incident.isWaiting ? (incident.isDrill ? c.infoWash : c.dangerWash) : c.surface,
        borderRadius: Corners.cardAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Pressable(
              onTap: () => context.push(Routes.incident(incident.id)),
              depth: .015,
              focusRadius: Corners.cardAll,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(incident.kind.icon, size: 22, color: color),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            [
                              if (incident.isDrill) 'Drill',
                              incident.kind.label,
                              incident.severity.label.toLowerCase(),
                            ].join(', '),
                            style: Type.smallStrong.tint(color),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          minutes.inMinutes < 1
                              ? 'Now'
                              : minutes.inDays < 1
                              ? Format.duration(minutes)
                              : Format.days(minutes.inDays),
                          style: Type.figure(
                            24,
                            weight: 700,
                          ).tint(incident.isWaiting ? color : c.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      about.isEmpty
                          ? incident.reporterName
                          : nameList([for (final entry in about) entry.participant.name]),
                      style: Type.title.ink(context),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        trek?.name ?? 'Trek not known',
                        if (incident.altitudeM case final altitude?) ref.altitude(altitude),
                        if (!incident.hasPosition) 'no position',
                      ].join(', '),
                      style: Type.body.soft(context),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final status in IncidentStatus.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: RoadStone(
                              cap: c.sun,
                              width: 17,
                              height: 23,
                              planted: false,
                              unpainted: incident.status.index < status.index,
                            ),
                          ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            incident.standing(now),
                            style: Type.smallStrong.tint(incident.isWaiting ? color : c.ink),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (canAnswer)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SunButton(
                label: 'I have seen it',
                icon: Icons.visibility_rounded,
                danger: !incident.isDrill,
                onPressed: () => moveOn(context, ref, incident, IncidentStatus.acknowledged),
              ),
            ),
        ],
      ),
    );
  }
}

/// The ones that are over, for anyone who has to look something up.
class ClosedIncidents extends ConsumerWidget {
  const ClosedIncidents(this.closed, {super.key});

  final List<Incident> closed;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RowGroup(
    children: [
      for (final incident in closed)
        TrailRow(
          icon: incident.kind.icon,
          title: '${incident.isDrill ? 'Drill: ' : ''}${incident.kind.label}',
          detail: [
            if (incident.trekId case final id?) ?ref.watch(trekByIdProvider(id))?.name,
            Format.date(incident.createdAt),
            if (incident.lasted case final time?)
              'closed after ${time.inDays < 1 ? Format.duration(time) : Format.days(time.inDays)}',
          ].join(', '),
          onTap: () => context.push(Routes.incident(incident.id)),
        ),
    ],
  );
}
