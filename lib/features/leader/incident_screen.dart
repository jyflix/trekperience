import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/phone/screen_light.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/store/incidents.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart' show nameList;
import 'batch_gate.dart';
import 'every_minute.dart';
import 'incident_hill.dart';
import 'incident_moves.dart';
import 'incident_parts.dart';
import 'incident_words.dart';

/// One incident, for everyone it concerns: how high it is and how far help has
/// come, what was said, who to call, and the one step to take next.
///
/// The leader of the batch and the safety desk move it on. The person who called
/// reads the same page and can say they are safe; an organiser can add a note.
class IncidentScreen extends StatelessWidget {
  const IncidentScreen({required this.incidentId, super.key});

  final String incidentId;

  @override
  Widget build(BuildContext context) => EveryMinute(
    builder: (context, ref, now) {
      final incident = ref.watch(incidentByIdProvider(incidentId));
      return incident == null
          ? const ClosedPage(
              title: 'Incident',
              what: 'Not for this account',
              why:
                  'Only the person who raised an incident, the people who run the batch and the '
                  'safety desk can open it.',
            )
          : ScreenLight(
              enabled: incident.isOpen,
              child: _IncidentPage(incident, now: now),
            );
    },
  );
}

class _IncidentPage extends ConsumerWidget {
  const _IncidentPage(this.incident, {required this.now});

  final Incident incident;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = incident.trekId == null ? null : ref.watch(trekByIdProvider(incident.trekId!));
    final standing = ref.watch(standingProvider(incident.id));
    final about = [
      for (final entry in ref.watch(aboutProvider(incident.id))) entry.participant.name,
    ];
    final scene = trek?.scene ?? EmptyState.quiet;
    final hour = now.hour + now.minute / 60;
    final onlyCaller = standing.isCaller && !standing.canMove;
    // Calling 112 is no part of a drill.
    final hasDock = incident.isOpen && (standing.canMove || !incident.isDrill);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: sceneBars(scene, hour),
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  _header(context, ref, trek, scene, hour, about),
                  SliverPadding(
                    padding: Space.page.copyWith(
                      bottom: 32 + (hasDock ? 0 : MediaQuery.paddingOf(context).bottom),
                    ),
                    sliver: SliverList.list(
                      children: Ascend.all([
                        if (incident.isDrill) const _DrillBand(),
                        _Call(incident),
                        const SizedBox(height: 22),
                        _Road(
                          incident,
                          now: now,
                          onMove: standing.canMove && incident.isOpen
                              ? (to) => moveOn(context, ref, incident, to)
                              : null,
                        ),
                        if (incident.isOpen && (onlyCaller || _isOwnSos(standing)))
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: QuietButton(
                              label: 'I am safe',
                              icon: Icons.check_rounded,
                              expand: true,
                              onPressed: () => askSafe(context, ref, incident),
                            ),
                          ),
                        IncidentLog(
                          incident: incident,
                          onNote: incident.isOpen || standing.canMove
                              ? () => writeNote(context, ref, incident)
                              : null,
                        ),
                        IncidentPeople(incident),
                        IncidentPlace(incident),
                        if (incident.isOpen) ...[
                          WhatToDo(incident.kind),
                          // A number that is on the page gets called, in a drill too.
                          if (!incident.isDrill) IncidentHelplines(trek),
                          const SizedBox(height: 22),
                          Text(
                            'This is a demo: what you do here stays on this phone. Real help is '
                            'called on 112.',
                            style: Type.small.soft(context),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            if (hasDock)
              BottomDock(
                child: switch (standing.canMove ? _next : null) {
                  final to? => SunButton(
                    label: _actionFor(to),
                    icon: to.icon,
                    danger: incident.isWaiting && !incident.isDrill,
                    onPressed: () => moveOn(context, ref, incident, to),
                  ),
                  null => SunButton(
                    label: 'Call 112',
                    icon: Icons.call_rounded,
                    onPressed: () => Outside.call(context, '112'),
                  ),
                },
              ),
          ],
        ),
      ),
    );
  }

  /// A leader who called for themselves has both the controls and the last word.
  bool _isOwnSos(Standing standing) => standing.isCaller && incident.kind == IncidentKind.sos;

  IncidentStatus get _next => IncidentStatus.values[incident.status.index + 1];

  static String _actionFor(IncidentStatus to) => switch (to) {
    IncidentStatus.responding => 'Help is on the way',
    IncidentStatus.resolved => 'Close it',
    _ => 'I have seen it',
  };

  Widget _header(
    BuildContext context,
    WidgetRef ref,
    Trek? trek,
    SceneSpec scene,
    double hour,
    List<String> about,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final height = math.min(372.0, screen.height * .46);
    final altitude = incident.altitudeM;
    final shown = altitude == null ? null : ref.altitude(altitude);
    return SceneHeader(
      scene: scene,
      hour: hour,
      // Opened from somewhere there is a back button, which pushes the title down.
      height: height + (Navigator.of(context).canPop() ? 46 : 0),
      kicker: Text(
        [
          if (incident.isDrill) 'Drill',
          '${incident.severity.label}${incident.isOpen ? '' : ', closed'}',
        ].join(', '),
      ),
      title: incident.kind.label,
      detail:
          '${about.isEmpty ? incident.reporterName : nameList(about)}, '
          '${Format.ago(incident.createdAt, now)}',
      foot: trek == null
          ? null
          : HillFoot(
              height: height * .54,
              child: IncidentHill(
                trek: trek,
                height: (metres) => ref.altitude(metres),
                beacons: [(incident: incident, flag: shown ?? '')],
                label: [
                  shown == null ? 'The height is not known' : 'At $shown on ${trek.name}',
                  incident.standing(now),
                ].join('. '),
              ),
            ),
    );
  }
}

/// A drill looks and works like the real thing, so it says what it is first.
class _DrillBand extends StatelessWidget {
  const _DrillBand();

  @override
  Widget build(BuildContext context) {
    final (wash, ink) = Tone.info.of(context.palette);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Panel(
        color: wash,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(Icons.school_rounded, size: 22, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'This is a drill. Do every step as if it were real, but do not call 112.',
                style: Type.smallStrong.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What was said when it was raised, large enough to take in at once.
class _Call extends StatelessWidget {
  const _Call(this.incident);

  final Incident incident;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          incident.note.isEmpty ? 'Raised without a word about what happened.' : incident.note,
          style: incident.note.length > 160
              ? Type.heading.vary(weight: 560).ink(context)
              : Type.title.vary(weight: 600, width: 100).copyWith(height: 1.28).ink(context),
        ),
        const SizedBox(height: 7),
        Text(
          '${incident.reporterName}, ${Format.day(incident.createdAt)}, '
          '${Format.time(incident.createdAt)}',
          style: Type.small.soft(context),
        ),
      ],
    ),
  );
}

/// How far it has come, with the same four stones the person who called sees.
/// Whoever handles it can tap a stone further on to go straight there.
class _Road extends StatelessWidget {
  const _Road(this.incident, {required this.now, required this.onMove});

  final Incident incident;
  final DateTime now;
  final ValueChanged<IncidentStatus>? onMove;

  @override
  Widget build(BuildContext context) => StoneRoad(
    cap: incident.isOpen ? null : context.palette.good,
    stops: [
      for (final status in IncidentStatus.values)
        RoadStop(
          status.stone,
          icon: status.icon,
          done: incident.status.index >= status.index,
          detail: switch (incident.stepTo(status)) {
            final step? => Format.time(step.at),
            null => null,
          },
          onTap: onMove == null || status.index <= incident.status.index
              ? null
              : () => onMove!(status),
        ),
    ],
  );
}
