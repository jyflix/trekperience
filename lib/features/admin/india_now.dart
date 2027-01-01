import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/map/india_map.dart';
import '../../core/map/india_shapes.dart' show indiaFrameHeight, indiaFrameWidth;
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/revenue.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'desk_data.dart';
import 'pulse.dart';

/// India at this moment: the batches that are out stand on it as milestones,
/// and the states people have booked for are warm.
class IndiaNow extends ConsumerStatefulWidget {
  const IndiaNow({super.key});

  @override
  ConsumerState<IndiaNow> createState() => _IndiaNowState();
}

class _IndiaNowState extends ConsumerState<IndiaNow> {
  /// The state whose number is being read.
  String? _state;
  String? _batch;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final out = ref.watch(trailBatchesProvider);
    final books = ref.watch(booksProvider);
    final going = seatsByState(books.batches, books.bookings, ref.watch(treksProvider));
    final most = going.seats.values.fold(0, math.max);
    final troubled = {for (final incident in ref.watch(deskIncidentsProvider)) ?incident.batchId};
    final picked = _batch ?? out.firstOrNull?.batch.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 460),
          child: AspectRatio(
            aspectRatio: indiaFrameWidth / indiaFrameHeight,
            child: IndiaMap(
              interactive: false,
              padding: const EdgeInsets.all(10),
              heat: {
                // Even one booking should show.
                for (final MapEntry(key: code, value: seats) in going.seats.entries)
                  code: .12 + .88 * seats / most,
              },
              pins: [
                for (final trail in out)
                  MapPin(
                    id: trail.batch.id,
                    lat: trail.trek.high.lat,
                    lng: trail.trek.high.lng,
                    color: troubled.contains(trail.batch.id) ? c.danger : Role.leader.cap,
                    label: [
                      trail.trek.name,
                      if (trail.day case final day?) 'day $day',
                      Format.plural(trail.people, 'person', 'people'),
                    ].join(', '),
                    pulse: true,
                  ),
              ],
              selected: picked,
              onPin: (pin) => setState(() {
                _batch = pin.id;
                _state = null;
              }),
              onState: (code) => setState(() => _state = code == _state ? null : code),
              semanticLabel: _spoken(out, going),
            ),
          ),
        ),
        const SizedBox(height: 6),
        _HeatKey(going: going, most: most, state: _state),
        const SizedBox(height: 18),
        if (out.isEmpty)
          const _NobodyOut()
        else
          RowGroup(
            children: [
              for (final trail in out) _OutRow(trail, calm: !troubled.contains(trail.batch.id)),
            ],
          ),
      ],
    );
  }

  static String _spoken(List<TrailBatch> out, StateSeats going) => [
    'Map of India.',
    out.isEmpty
        ? 'Nobody is on the trail.'
        : 'On the trail: ${out.map((trail) => '${trail.trek.name} in ${trail.trek.state}').join(', ')}.',
    if (going.seats.isNotEmpty)
      'People booked: ${[for (final MapEntry(key: code, value: seats) in going.seats.entries) '${going.names[code]!.join(' and ')} $seats'].join(', ')}.',
  ].join(' ');
}

/// Says what the colour means, and the number behind a state once it is
/// tapped.
class _HeatKey extends StatelessWidget {
  const _HeatKey({required this.going, required this.most, required this.state});

  final StateSeats going;
  final int most;
  final String? state;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final code = state;
    if (most == 0) {
      return Text(
        'No bookings on batches to come.',
        style: Type.small.soft(context),
        textAlign: TextAlign.center,
      );
    }
    final (left, right) = code == null
        ? ('Booked on batches to come', null)
        : (
            going.names[code]?.join(' and ') ?? IndiaGeometry.names[code]!,
            Format.plural(going.seats[code] ?? 0, 'person', 'people'),
          );
    return AnimatedSwitcher(
      duration: Motion.base,
      transitionBuilder: plainFade,
      child: Wrap(
        key: ValueKey(code),
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Text(
            left,
            style: code == null ? Type.small.soft(context) : Type.smallStrong.ink(context),
          ),
          if (right != null)
            Text(right, style: Type.smallStrong.ink(context))
          else
            ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('1', style: Type.caption.soft(context)),
                  const SizedBox(width: 6),
                  for (final share in const [.12, .4, .7, 1.0])
                    Container(
                      width: 18,
                      height: 12,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: BoxDecoration(
                        color: Color.lerp(c.sunWash, c.sun, share),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Text('$most', style: Type.caption.soft(context)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OutRow extends StatelessWidget {
  const _OutRow(this.trail, {required this.calm});

  final TrailBatch trail;
  final bool calm;

  @override
  Widget build(BuildContext context) => TrailRow(
    leading: SizedBox(
      width: 46,
      height: 54,
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 8)),
        child: Diorama(scene: trail.trek.scene, alive: false),
      ),
    ),
    title: trail.trek.name,
    detail: [
      if (trail.day case final day?) 'Day $day of ${trail.batch.days}' else 'Past its last day',
      Format.plural(trail.people, 'person', 'people'),
      if (trail.leader case final leader?) 'with ${leader.name}' else 'no leader',
      if (!calm) 'open incident',
    ].join(', '),
    onTap: () => context.go(Routes.safety),
  );
}

/// An empty trail is normal between seasons, so this only says who goes next.
class _NobodyOut extends ConsumerWidget {
  const _NobodyOut();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    Batch? next;
    for (final batch in ref.watch(batchesProvider)) {
      if (batch.status != BatchStatus.open || today.daysUntil(batch.start) < 0) continue;
      if (next == null || batch.start.isBefore(next.start)) next = batch;
    }
    final trek = next == null ? null : ref.watch(trekByIdProvider(next.trekId));
    return Text(
      next == null || trek == null
          ? 'Nobody is on the trail today.'
          : 'Nobody is on the trail today. ${trek.name} starts on ${Format.day(next.start)}.',
      style: Type.body.soft(context),
      textAlign: TextAlign.center,
    );
  }
}
