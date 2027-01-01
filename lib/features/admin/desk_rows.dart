import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'beacons.dart';
import 'desk_data.dart';
import 'running_time.dart';

/// The same incidents as on the map, in the order the desk should take them.
class DeskRows extends StatelessWidget {
  const DeskRows(this.open, {super.key});

  final List<Incident> open;

  @override
  Widget build(BuildContext context) {
    final answered = [
      for (final incident in open)
        if (!incident.isUnanswered) incident,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final incident in open)
          if (incident.isUnanswered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _DeskRow(incident, key: ValueKey(incident.id)),
            ),
        if (answered.isNotEmpty)
          RowGroup(
            children: [
              for (final incident in answered) _DeskRow(incident, key: ValueKey(incident.id)),
            ],
          ),
      ],
    );
  }
}

class _DeskRow extends ConsumerWidget {
  const _DeskRow(this.incident, {super.key});

  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final waiting = incident.isUnanswered;
    final color = beaconColor(incident, c);
    final trek = incident.trekId == null ? null : ref.watch(trekByIdProvider(incident.trekId!));
    final step = incident.lastStep;
    final row = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            BeaconMark(incident),
            const SizedBox(width: 10),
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
            SinceWithin(
              .36,
              incident.createdAt,
              style: Type.figure(waiting ? 30 : 22, weight: 700).tint(waiting ? color : c.ink),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 38, top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(incident.who, style: (waiting ? Type.title : Type.heading).ink(context)),
              const SizedBox(height: 3),
              Text(
                [
                  incident.placeOf(trek, feet: ref.feet),
                  if (!incident.hasPosition) 'no position',
                  if (incident.isAboutOthers) 'raised by ${incident.reporterName}',
                ].join(', '),
                style: Type.small.ink(context),
              ),
              const SizedBox(height: 3),
              Text(
                waiting || step == null
                    ? 'Not answered since ${Format.time(incident.createdAt)}'
                    : '${step.status!.label} ${Format.ago(step.at, ref.watch(clockProvider)())} '
                          'by ${step.byName}',
                style: waiting ? Type.smallStrong.tint(color) : Type.small.soft(context),
              ),
            ],
          ),
        ),
      ],
    );
    return MergeSemantics(
      child: Pressable(
        onTap: () => context.push(Routes.incident(incident.id)),
        depth: .015,
        focusRadius: Corners.cardAll,
        child: waiting
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: incident.isDrill ? c.infoWash : c.dangerWash,
                  borderRadius: Corners.cardAll,
                ),
                child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 18, 16), child: row),
              )
            : Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: row),
      ),
    );
  }
}

/// The ones that are over, for anyone who has to look something up.
class ClosedRows extends ConsumerWidget {
  const ClosedRows(this.closed, {super.key});

  final List<Incident> closed;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RowGroup(
    children: [
      for (final incident in closed)
        TrailRow(
          title: '${incident.isDrill ? 'Drill: ' : ''}${incident.kind.label}, ${incident.who}',
          detail: [
            if (incident.trekId case final id?)
              ref.watch(trekByIdProvider(id))?.name ?? 'Trek gone',
            Format.date(incident.createdAt),
            if (incident.lastStep case final end?)
              'closed after ${runningTime(end.at.difference(incident.createdAt))}',
          ].join(', '),
          onTap: () => context.push(Routes.incident(incident.id)),
        ),
    ],
  );
}
