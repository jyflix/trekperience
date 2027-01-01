import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'people_filter.dart' show spoken;

/// Treks that can be on the list or taken off it, by name, with the ones in
/// [first] before the others. What is still on the approvals desk, or was
/// refused there, is not among them.
List<Trek> listedTreks(Iterable<Trek> treks, {String typed = '', Set<String> first = const {}}) {
  final words = spoken(typed).split(' ');
  return [
    for (final trek in treks)
      if (trek.status == TrekStatus.live || trek.status == TrekStatus.paused)
        if (words.every(spoken('${trek.name} ${trek.state}').contains)) trek,
  ]..sort((a, b) {
    final ahead = first.contains(a.id);
    if (ahead != first.contains(b.id)) return ahead ? -1 : 1;
    return a.name.compareTo(b.name);
  });
}

/// A trek with the switch that shows it to trekkers.
class TrekSwitch extends ConsumerWidget {
  const TrekSwitch(this.trek, {super.key});

  final Trek trek;

  Future<void> _flip(BuildContext context, WidgetRef ref, int booked) async {
    final pause = trek.status == TrekStatus.live;
    if (pause) {
      final sure = await showTrailSheet<bool>(
        context,
        title: 'Pause ${trek.name}?',
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Trekkers no longer find it, nobody can book it, and no new batch can be opened.',
              style: Type.body.ink(context),
            ),
            const SizedBox(height: 10),
            Text(
              booked == 0
                  ? 'Nobody is booked on a batch to come.'
                  : '${Format.plural(booked, 'person is', 'people are')} booked on batches to come. '
                        'Those go ahead unless the organiser cancels them.',
              style: Type.body.soft(context),
            ),
            const SizedBox(height: 20),
            SunButton(label: 'Pause it', onPressed: () => Navigator.pop(context, true)),
          ],
        ),
      );
      if (sure != true || !context.mounted) return;
    }
    if (attemptDo(context, () => ref.read(treksProvider.notifier).setPaused(trek.id, pause))) {
      Haptics.land();
      showToast(
        context,
        pause
            ? '${trek.name} is paused.'
            : trek.isClosed
            ? '${trek.name} is listed again, as closed.'
            : '${trek.name} is listed again.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final live = trek.status == TrekStatus.live;
    final today = ref.watch(todayProvider);
    final ahead = [
      for (final batch in ref.watch(batchesProvider))
        if (batch.trekId == trek.id &&
            batch.status == BatchStatus.open &&
            today.daysUntil(batch.start) > 0)
          batch,
    ];
    final booked = ahead.fold(0, (sum, batch) => sum + ref.watch(headsProvider(batch.id)));
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            _Thumb(trek, live: live),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trek.name,
                    style: Type.bodyStrong.copyWith(color: live ? c.ink : c.inkSoft, height: 1.25),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (!live) 'Paused',
                      if (ahead.isEmpty)
                        live ? 'No batches' : 'no batches'
                      else ...[
                        Format.plural(ahead.length, 'batch', 'batches'),
                        '$booked booked',
                      ],
                    ].join(', '),
                    style: Type.small.soft(context),
                  ),
                  if (trek.isClosed) ...[
                    const SizedBox(height: 5),
                    const Tag(
                      'Closed by the authorities',
                      tone: Tone.danger,
                      icon: Icons.block_rounded,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch(value: live, onChanged: (_) => _flip(context, ref, booked)),
          ],
        ),
      ),
    );
  }
}

/// The trek's own view. It loses its colour while the trek is paused.
class _Thumb extends StatelessWidget {
  const _Thumb(this.trek, {required this.live});

  final Trek trek;
  final bool live;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(end: live ? 1 : 0),
    duration: Motion.grand,
    curve: Motion.ascend,
    builder: (_, colour, view) =>
        ColorFiltered(colorFilter: ColorFilter.matrix(_wash(colour)), child: view),
    child: SizedBox(
      width: 50,
      height: 60,
      child: RepaintBoundary(
        child: ClipPath(
          clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 8)),
          child: Diorama(scene: trek.scene, alive: false),
        ),
      ),
    ),
  );

  /// 1 leaves a picture as it is, 0 takes the colour out.
  static List<double> _wash(double s) {
    const r = .213, g = .715, b = .072;
    final i = 1 - s;
    return [
      ...[r * i + s, g * i, b * i, 0, 0],
      ...[r * i, g * i + s, b * i, 0, 0],
      ...[r * i, g * i, b * i + s, 0, 0],
      ...[0, 0, 0, 1, 0],
    ];
  }
}
