import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../domain/domain.dart';
import 'trail_plan.dart';

/// The next place, as a milestone standing at the edge of the scene with the
/// distance still to go.
///
/// It is bare rock until you get there. Then its cap is painted, a few words
/// say where you are, it sinks into the ridge, and the next one comes up.
class NextStone extends ConsumerStatefulWidget {
  const NextStone({required this.trek, this.isSmall = false, super.key});

  final Trek trek;

  /// For a low scene.
  final bool isSmall;

  @override
  ConsumerState<NextStone> createState() => _NextStoneState();
}

class _NextStoneState extends ConsumerState<NextStone> with TickerProviderStateMixin {
  /// 0 under the ridge, 1 standing on it.
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 620))
    ..addStatusListener(_onRise);

  /// How long a painted stone is left to be looked at.
  late final _stay = AnimationController(vsync: this)..addStatusListener(_onStay);

  late Waypoint _place;

  /// The place on the stone has been reached.
  late bool _reached;

  @override
  void initState() {
    super.initState();
    _stand();
    _rise.forward();
  }

  void _stand() {
    final next = ref.read(myLiveTrekProvider).nextOn(widget.trek);
    _place = next ?? widget.trek.waypoints.last;
    _reached = next == null;
  }

  void _onNext(Waypoint? next) {
    if (_reached || next == _place) return;
    final live = ref.read(myLiveTrekProvider);
    setState(() => _reached = true);
    Haptics.land();
    if (next == null) return;
    // A simulated walk at full speed is at the next place seconds later.
    final hurry = live.simulated ? ref.read(liveTrekProvider.notifier).pace : 1;
    _stay
      ..duration = live.simulated
          ? Duration(milliseconds: 1200 + 1800 ~/ hurry)
          : const Duration(seconds: 15)
      ..forward(from: 0);
  }

  void _onStay(AnimationStatus status) {
    if (status == AnimationStatus.completed) _rise.reverse();
  }

  void _onRise(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    setState(_stand);
    _rise.forward();
  }

  @override
  void dispose() {
    _rise.dispose();
    _stay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      myLiveTrekProvider.select((live) => live.isOn ? live.nextOn(widget.trek) : _place),
      (_, next) => _onNext(next),
    );
    final still = Motion.reduced(context);
    return Row(
      // The words stand level with the cap, clear of the walkers on the path.
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRect(
          // Room at the sides for the grass, none below the ground line.
          clipper: const _GroundLine(),
          child: AnimatedBuilder(
            animation: _rise,
            builder: (_, stone) => still
                ? Opacity(opacity: _rise.value, child: stone)
                : FractionalTranslation(
                    translation: Offset(0, 1 - Motion.ascend.transform(_rise.value)),
                    child: stone,
                  ),
            // Another place is another stone, not this one scrubbed clean.
            child: _Stone(
              key: ValueKey(_place.km),
              place: _place,
              reached: _reached,
              trek: widget.trek,
              isSmall: widget.isSmall,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: _Arrival(show: _reached, place: _place),
        ),
      ],
    );
  }
}

class _GroundLine extends CustomClipper<Rect> {
  const _GroundLine();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-20, -20, size.width + 20, size.height);

  @override
  bool shouldReclip(_GroundLine old) => false;
}

class _Stone extends ConsumerWidget {
  const _Stone({
    required this.place,
    required this.reached,
    required this.trek,
    required this.isSmall,
    super.key,
  });

  final Waypoint place;
  final bool reached;
  final Trek trek;
  final bool isSmall;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(
      myLiveTrekProvider.select(
        (live) => ((place.km - live.alongOf(trek)).clamp(0.0, 999.0) * 10).round() / 10,
      ),
    );
    // Bare rock turns dark at night, a painted face does not.
    final ink = context.palette.night && !reached ? Colors.white : StonePaint.ink;
    final name = placeName(place);
    return Semantics(
      label: reached ? '$name, reached' : '$name, ${Format.km(left)} to go',
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: RoadStone(
          cap: context.palette.sun,
          width: 106,
          height: isSmall ? 118 : 140,
          capShare: .35,
          unpainted: !reached,
          seed: place.km.round() + 3,
          onCap: KindGlyph(place.kind, color: ink, size: isSmall ? 25 : 30),
          child: SizedBox(
            width: 92,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SnugText(
                  name,
                  lines: 2,
                  align: TextAlign.center,
                  style: Type.smallStrong.copyWith(color: ink, height: 1.12),
                ),
                SizedBox(height: isSmall ? 2 : 5),
                // Once there, what counts is no longer how far but how high.
                if (reached)
                  AltitudeFigure(place.altitudeM, size: 27, color: ink)
                else
                  RollingNumber(
                    left,
                    decimals: 1,
                    style: Type.figure(29).copyWith(color: ink),
                    suffix: ' km',
                    suffixStyle: Type.figure(16, weight: 560).copyWith(color: ink),
                    duration: const Duration(milliseconds: 240),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A few words when a place is reached, on a plate that slides out from behind
/// its stone.
class _Arrival extends ConsumerWidget {
  const _Arrival({required this.show, required this.place});

  final bool show;
  final Waypoint place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final simulated = ref.watch(myLiveTrekProvider.select((live) => live.simulated));
    final name = placeName(place);
    return Semantics(
      liveRegion: true,
      child: AnimatedSwitcher(
        duration: Motion.settle,
        reverseDuration: Motion.base,
        switchInCurve: Motion.ascend,
        switchOutCurve: Motion.descend,
        transitionBuilder: (child, t) => FadeTransition(
          opacity: t,
          child: SlideTransition(
            position: Tween(
              begin: Motion.reduced(context) ? Offset.zero : const Offset(-.18, 0),
              end: Offset.zero,
            ).animate(t),
            child: child,
          ),
        ),
        layoutBuilder: (now, before) => Stack(children: [...before, ?now]),
        child: !show
            ? const SizedBox.shrink()
            : Container(
                key: ValueKey(place.km),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
                decoration: BoxDecoration(color: c.ink, borderRadius: Corners.controlAll),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      // A real walk only knows how far somebody went, not
                      // whether it was along the route.
                      simulated ? 'Reached $name' : 'Near $name',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Type.label.copyWith(color: c.surface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Format.km(place.km)} from the start',
                      style: Type.small.copyWith(color: c.surface),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// What kind of place it is, as one sign.
class KindGlyph extends StatelessWidget {
  const KindGlyph(this.kind, {required this.color, this.size = 24, super.key});

  final WaypointKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => kind == WaypointKind.camp
      ? CustomPaint(size: Size.square(size), painter: _TentPainter(color))
      : Icon(
          switch (kind) {
            WaypointKind.village => Icons.cottage_rounded,
            WaypointKind.camp || WaypointKind.summit => Icons.flag_rounded,
            WaypointKind.lake => Icons.water_rounded,
            WaypointKind.meadow => Icons.grass_rounded,
            WaypointKind.pass => Icons.landscape_rounded,
            WaypointKind.water => Icons.water_drop_rounded,
            WaypointKind.fort => Icons.fort_rounded,
            WaypointKind.bridge => Icons.waves_rounded,
            WaypointKind.viewpoint => Icons.visibility_rounded,
            WaypointKind.beach => Icons.beach_access_rounded,
            WaypointKind.monastery => Icons.temple_buddhist_rounded,
          },
          size: size,
          color: color,
        );
}

/// The icon font has houses for a camp, and nobody camps in a house.
class _TentPainter extends CustomPainter {
  const _TentPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final tent = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(w * .5, h * .14)
      ..lineTo(w * .98, h * .86)
      ..lineTo(w * .02, h * .86)
      ..close()
      ..moveTo(w * .5, h * .46)
      ..lineTo(w * .70, h * .86)
      ..lineTo(w * .30, h * .86)
      ..close();
    canvas
      ..drawPath(tent, Paint()..color = color)
      ..drawLine(
        Offset(w * .5, h * .18),
        Offset(w * .40, h * .03),
        Paint()
          ..color = color
          ..strokeWidth = w * .08
          ..strokeCap = StrokeCap.round,
      )
      ..drawLine(
        Offset(w * .5, h * .18),
        Offset(w * .60, h * .03),
        Paint()
          ..color = color
          ..strokeWidth = w * .08
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(_TentPainter old) => old.color != color;
}
