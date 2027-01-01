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
import '../data/store/clock.dart';
import '../data/store/incidents.dart';
import '../data/store/treks.dart';
import '../domain/dates.dart';
import 'routes.dart';

/// Rises from behind the ridge while something is going on that you should be
/// able to get back to with one tap, wherever you look around: an SOS of yours
/// that is still open or, when there is none, a walk.
class LiveStrip extends ConsumerStatefulWidget {
  const LiveStrip({required this.hidden, super.key});

  /// On the trail tab itself there is nothing to go back to.
  final bool hidden;

  static const double height = 58;

  @override
  ConsumerState<LiveStrip> createState() => _LiveStripState();
}

class _LiveStripState extends ConsumerState<LiveStrip> {
  /// What it showed last, for as long as it takes to sink away again.
  Widget _last = const SizedBox();

  @override
  Widget build(BuildContext context) {
    final now = widget.hidden ? null : _sos() ?? _walk();
    if (now != null) _last = now;
    final on = now != null;
    return TweenAnimationBuilder(
      tween: Tween(end: on ? 1.0 : 0.0),
      duration: on ? Motion.settle : Motion.base,
      curve: on ? Motion.ascend : Motion.descend,
      builder: (context, t, child) => SizedBox(
        height: LiveStrip.height * t,
        child: t == 0
            ? null
            : OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: LiveStrip.height,
                maxHeight: LiveStrip.height,
                child: child,
              ),
      ),
      child: _last,
    );
  }

  Widget? _sos() {
    final sos = ref.watch(mySosProvider);
    if (sos == null) return null;
    final at = sos.createdAt;
    final since = at.isSameDay(ref.watch(todayProvider)) ? Format.time(at) : Format.day(at);
    return _Plank(
      route: Routes.sos,
      label: 'Your SOS is open since $since. Back to it',
      color: Palette.sos,
      ink: Colors.white,
      mark: const Icon(Icons.sos_rounded, size: 24, color: Colors.white),
      words: 'SOS open since $since',
    );
  }

  Widget? _walk() {
    final live = ref.watch(
      myLiveTrekProvider.select(
        (l) =>
            (phase: l.phase, trekId: l.trekId, km: l.km, up: l.altitudeM, isSimulated: l.simulated),
      ),
    );
    if (live.phase == LivePhase.idle) return null;
    final c = context.palette;
    final name = live.trekId == null
        ? ''
        : ref.watch(trekByIdProvider(live.trekId!).select((trek) => trek?.name)) ?? '';
    final state = switch (live.phase) {
      _ when live.isSimulated => 'Simulated, ',
      LivePhase.paused => 'Paused, ',
      LivePhase.arrived => 'Arrived, ',
      LivePhase.running || LivePhase.idle => '',
    };
    return _Plank(
      route: Routes.trail,
      label: 'Back to your ${live.isSimulated ? 'simulated ' : ''}walk on $name',
      color: c.ink,
      ink: c.surface,
      mark: _Beat(on: live.phase == LivePhase.running),
      words: '$state$name',
      figures: '${Format.km(live.km)}  ·  ${ref.altitude(live.up)}',
    );
  }
}

class _Plank extends StatelessWidget {
  const _Plank({
    required this.route,
    required this.label,
    required this.color,
    required this.ink,
    required this.mark,
    required this.words,
    this.figures,
  });

  final String route;
  final String label;
  final Color color;
  final Color ink;
  final Widget mark;
  final String words;
  final String? figures;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Pressable(
      onTap: () => openRoute(context, route),
      label: label,
      focusRadius: Corners.controlAll,
      // Its height is fixed, so its letters can grow only so far.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: color, borderRadius: Corners.controlAll),
          child: Row(
            children: [
              mark,
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  words,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.smallStrong.copyWith(color: ink),
                ),
              ),
              if (figures case final figures?) ...[
                const SizedBox(width: 10),
                Text(figures, style: Type.figure(15).copyWith(color: ink)),
              ],
            ],
          ),
        ),
      ),
    ),
  );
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
