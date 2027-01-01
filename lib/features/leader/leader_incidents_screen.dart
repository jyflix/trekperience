import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/role_scene.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/guard.dart';
import '../../data/store/incidents.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'every_minute.dart';
import 'incident_hill.dart';
import 'incident_rows.dart';
import 'incident_words.dart';
import 'leader_batches.dart';
import 'raise_sheet.dart';

/// The incidents on a leader's batches: what is open burns on the hill and
/// stands on top of the page, what is over is kept below.
///
/// On most days nothing is open. Then the hill is dark, and the page only says
/// how to raise one.
class LeaderIncidentsScreen extends StatelessWidget {
  const LeaderIncidentsScreen({super.key});

  @override
  Widget build(BuildContext context) => EveryMinute(
    builder: (context, ref, now) {
      final all = ref.watch(visibleIncidentsProvider);
      // What nobody has answered comes first, then whoever has waited longest.
      // The safety desk takes them in the same order.
      final open = [
        for (final incident in all)
          if (incident.isOpen) incident,
      ]..sort(byWaiting);
      final closed = [
        for (final incident in all)
          if (!incident.isOpen) incident,
      ];
      final leads = ref.watch(guardProvider).can(Permission.handleBatchIncidents);
      final batch = leads ? ref.watch(currentBatchProvider) : null;
      final hour = now.hour + now.minute / 60;
      final trekId = open.firstOrNull?.trekId ?? batch?.trekId ?? closed.firstOrNull?.trekId;
      final trek = trekId == null ? null : ref.watch(trekByIdProvider(trekId));
      final scene = trek?.scene ?? ref.watch(guardProvider).role.scene;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: sceneBars(scene, hour),
        child: TabPage(
          header: _header(context, ref, open, closed, trek, scene, now),
          children: Ascend.all([
            if (open.isEmpty)
              Text(
                leads
                    ? 'Nothing is open on your batches. If something happens, raise it early: '
                          'you can always close it again.'
                    : 'Nothing you raised is open.',
                style: Type.body.ink(context),
              ),
            for (final incident in open)
              Padding(
                key: ValueKey(incident.id),
                padding: const EdgeInsets.only(bottom: 12),
                child: OpenIncident(incident, now: now),
              ),
            const SizedBox(height: 16),
            if (batch != null) ...[
              QuietButton(
                label: 'Raise an incident',
                icon: Icons.emergency_outlined,
                danger: true,
                expand: true,
                // From the tab's own context it would open under the tab bar.
                onPressed: () =>
                    raiseIncident(Navigator.of(context, rootNavigator: true).context, batch: batch),
              ),
              const SizedBox(height: 10),
              Text(
                'The safety desk and your organiser get a notice. You can move it on and close '
                'it yourself.',
                style: Type.small.soft(context),
              ),
            ] else ...[
              if (leads)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'You are not out with a batch today, so there is nobody to raise one for. '
                    'For yourself there is the SOS.',
                    style: Type.body.soft(context),
                  ),
                ),
              QuietButton(
                label: 'Open the SOS',
                icon: Icons.sos_rounded,
                expand: true,
                onPressed: () => context.push(Routes.sos),
              ),
            ],
            if (closed.isNotEmpty) ...[const SectionTitle('Closed'), ClosedIncidents(closed)],
          ]),
        ),
      );
    },
  );

  Widget _header(
    BuildContext context,
    WidgetRef ref,
    List<Incident> open,
    List<Incident> closed,
    Trek? trek,
    SceneSpec scene,
    DateTime now,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final height = math.min(330.0, screen.height * .42);
    final waiting = open.where((incident) => incident.isWaiting).length;
    final last = closed.where((incident) => !incident.isDrill).firstOrNull;
    final (title, detail) = switch (open.length) {
      0 => (
        'All quiet',
        last == null ? 'No incident so far' : 'The last one was ${Format.ago(last.createdAt, now)}',
      ),
      final count => (
        Format.plural(count, 'open incident'),
        switch (waiting) {
          0 => count == 1 ? 'Somebody is on it' : 'Somebody is on each of them',
          1 => count == 1 ? 'Nobody has answered yet' : 'One is not answered',
          _ => '$waiting are not answered',
        },
      ),
    };
    return SceneHeader(
      scene: scene,
      hour: now.hour + now.minute / 60,
      height: height,
      kicker: const Text('Incidents'),
      title: title,
      detail: detail,
      foot: trek == null
          ? null
          : HillFoot(
              height: height * .5,
              child: IncidentHill(
                trek: trek,
                showsHelp: false,
                height: (metres) => ref.altitude(metres),
                beacons: [
                  for (final incident in open)
                    if (incident.trekId == trek.id)
                      (incident: incident, flag: whoShort(ref, incident)),
                ],
                label: open.isEmpty ? '${trek.name}, no light on the hill' : '$title. $detail',
              ),
            ),
    );
  }
}
