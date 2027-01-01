import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../common/open_route.dart';
import '../common/units.dart';
import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/space.dart';
import '../core/theme/type.dart';
import '../core/util/format.dart';
import '../data/live/live_trek.dart';
import '../data/store/treks.dart';
import 'routes.dart';

/// Rises from behind the ridge while a walk is on, so you can look around the
/// app and get back to it with one tap.
class LiveStrip extends ConsumerWidget {
  const LiveStrip({required this.hidden, super.key});

  /// On the trail tab itself there is nothing to go back to.
  final bool hidden;

  static const double height = 58;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(
      myLiveTrekProvider.select(
        (l) => (phase: l.phase, trekId: l.trekId, km: l.km, up: l.altitudeM),
      ),
    );
    final on = !hidden && live.phase != LivePhase.idle;
    final c = context.palette;
    final name = live.trekId == null
        ? ''
        : ref.watch(trekByIdProvider(live.trekId!).select((trek) => trek?.name)) ?? '';
    return TweenAnimationBuilder(
      tween: Tween(end: on ? 1.0 : 0.0),
      duration: on ? Motion.settle : Motion.base,
      curve: on ? Motion.ascend : Motion.descend,
      builder: (context, t, child) => SizedBox(
        height: height * t,
        child: t == 0
            ? null
            : OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: height,
                maxHeight: height,
                child: child,
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Pressable(
          onTap: () => openRoute(context, Routes.trail),
          label: 'Back to your walk on $name',
          focusRadius: Corners.controlAll,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: c.ink, borderRadius: Corners.controlAll),
            child: Row(
              children: [
                _Beat(on: on && live.phase == LivePhase.running),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    switch (live.phase) {
                      LivePhase.paused => 'Paused, $name',
                      LivePhase.arrived => 'Arrived, $name',
                      LivePhase.running || LivePhase.idle => name,
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Type.smallStrong.copyWith(color: c.surface),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${Format.km(live.km)}  ·  ${ref.altitude(live.up)}',
                  style: Type.figure(15).copyWith(color: c.surface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Beat extends StatefulWidget {
  const _Beat({required this.on});

  final bool on;

  @override
  State<_Beat> createState() => _BeatState();
}

class _BeatState extends State<_Beat> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(_Beat old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    final on = widget.on && !Motion.reduced(context);
    if (on == _c.isAnimating) return;
    on ? _c.repeat(reverse: true) : _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 1.0, end: .35).animate(_c),
    child: SizedBox.square(
      dimension: 10,
      child: DecoratedBox(
        decoration: BoxDecoration(color: context.palette.sun, shape: BoxShape.circle),
      ),
    ),
  );
}
