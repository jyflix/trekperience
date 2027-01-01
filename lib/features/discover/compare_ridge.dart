import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/noise.dart' show Noise, clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/ui/layout.dart' show EmptyState;
import '../../domain/domain.dart';
import 'compare_facts.dart' show Side;

/// The jagged line two countries meet at. It leans like a hillside, and turns
/// about [centre] when they change places.
@immutable
class RidgeLine {
  const RidgeLine({required this.size, required this.centre, required this.turn});

  final Size size;
  final Offset centre;

  /// Half turns away from rest. At 1 and -1 the two sides have changed places.
  final double turn;

  static const _lean = 69 * math.pi / 180;

  /// Crests and saddles along the line, and how far each stands off it.
  static final List<Offset> _skyline = () {
    final noise = Noise(23);
    final points = <Offset>[];
    var crest = false;
    for (var x = -1000.0; x < 1000; x += noise.range(9, 25)) {
      points.add(Offset(x, crest ? noise.range(3, 13) : noise.range(-9, 0)));
      crest = !crest;
    }
    return points;
  }();

  double get _angle => -_lean + turn * math.pi;
  Offset get _along => Offset(math.cos(_angle), math.sin(_angle));

  /// Points away from the line, into the country on [side].
  Offset into(Side side) {
    final d = _along;
    return side == Side.a ? Offset(d.dy, -d.dx) : Offset(-d.dy, d.dx);
  }

  /// How far the line has to go into [side] to leave nothing of it.
  double reach(Side side) {
    final n = into(side);
    return [
      for (final corner in [
        Offset.zero,
        size.topRight(Offset.zero),
        size.bottomLeft(Offset.zero),
        size.bottomRight(Offset.zero),
      ])
        (corner - centre).dx * n.dx + (corner - centre).dy * n.dy,
    ].reduce(math.max);
  }

  /// The line itself, moved [away] into [side].
  Path line({Side side = Side.a, double away = 0}) {
    final d = _along, up = into(Side.a), from = centre + into(side) * away;
    final path = Path();
    for (final (i, point) in _skyline.indexed) {
      final Offset(:dx, :dy) = from + d * point.dx + up * point.dy;
      i == 0 ? path.moveTo(dx, dy) : path.lineTo(dx, dy);
    }
    return path;
  }

  /// Everything on [side], from the line outwards.
  Path country(Side side, {double away = 0}) {
    final d = _along, n = into(side) * 2000;
    final ends = (centre + d * _skyline.last.dx + n, centre + d * _skyline.first.dx + n);
    return line(side: side, away: away)
      ..lineTo(ends.$1.dx, ends.$1.dy)
      ..lineTo(ends.$2.dx, ends.$2.dy)
      ..close();
  }
}

/// Two treks in one picture, divided by a ridge.
///
/// When they change places the ridge swings round like the hand of a clock and
/// each country follows its side. A newly chosen trek comes in over a ridge of
/// its own, from the corner.
class SplitScene extends StatefulWidget {
  const SplitScene({
    required this.a,
    required this.b,
    required this.turn,
    required this.centre,
    required this.sceneHeight,
    this.rise = 0,
    super.key,
  });

  final Trek? a, b;
  final Animation<double> turn;
  final Offset centre;

  /// The scenes keep this height while the box closes over them.
  final double sceneHeight;

  /// How far the scenes have slid up.
  final double rise;

  @override
  State<SplitScene> createState() => _SplitSceneState();
}

class _SplitSceneState extends State<SplitScene> with SingleTickerProviderStateMixin {
  late final _arrive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final _frames = Listenable.merge([widget.turn, _arrive]);

  /// What stood on a side before the trek that is coming in.
  final _before = <Side, Trek?>{};

  @override
  void didUpdateWidget(SplitScene old) {
    super.didUpdateWidget(old);
    final a = widget.a?.id, b = widget.b?.id;
    if (a == old.a?.id && b == old.b?.id) return;
    _before.clear();
    final swapped = a == old.b?.id && b == old.a?.id;
    if (swapped || Motion.reduced(context)) {
      _arrive.value = 1;
      return;
    }
    if (a != old.a?.id) _before[Side.a] = old.a;
    if (b != old.b?.id) _before[Side.b] = old.b;
    _arrive.forward(from: 0);
  }

  @override
  void dispose() {
    _arrive.dispose();
    super.dispose();
  }

  double _away(RidgeLine ridge, Side side) =>
      ridge.reach(side) * 1.06 * (1 - Motion.ascend.transform(_arrive.value));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      RidgeLine ridge() =>
          RidgeLine(size: box.biggest, centre: widget.centre, turn: widget.turn.value);
      return TiltBuilder(
        builder: (context, tilt) => Stack(
          fit: StackFit.expand,
          children: [
            for (final MapEntry(key: side, value: trek) in _before.entries)
              _country(ridge, side, trek, tilt, key: ValueKey(('before', side))),
            for (final (side, trek) in [(Side.a, widget.a), (Side.b, widget.b)])
              _country(
                ridge,
                side,
                trek,
                tilt,
                arriving: _before.containsKey(side),
                key: ValueKey(trek?.id ?? side),
              ),
            IgnorePointer(
              child: CustomPaint(
                painter: _RidgePainter(
                  frames: _frames,
                  ridge: ridge,
                  arrivals: () => _arrive.value == 1
                      ? const {}
                      : {for (final side in _before.keys) side: _away(ridge(), side)},
                  color: context.palette.ground,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _country(
    RidgeLine Function() ridge,
    Side side,
    Trek? trek,
    ValueListenable<Offset> tilt, {
    required Key key,
    bool arriving = false,
  }) => ClipPath(
    key: key,
    clipper: _CountryClipper(
      frames: _frames,
      path: () {
        final line = ridge();
        return line.country(side, away: arriving ? _away(line, side) : 0);
      },
    ),
    child: trek == null
        ? const _Unpainted()
        : LayoutBuilder(
            builder: (context, box) {
              // Wider than the page, so that its middle can stand in the
              // middle of whichever side it is on.
              final spare = box.maxWidth * .3;
              return AnimatedBuilder(
                animation: widget.turn,
                builder: (context, child) {
                  final gone = (1 - math.cos(widget.turn.value * math.pi)) / 2;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: -spare * clamp01(side == Side.a ? 1 - gone : gone),
                        top: -widget.rise,
                        width: box.maxWidth + spare,
                        height: widget.sceneHeight,
                        child: child!,
                      ),
                    ],
                  );
                },
                child: Diorama(scene: trek.scene, shift: tilt),
              );
            },
          ),
  );
}

/// A side nobody has chosen yet: hills, but without their colours.
class _Unpainted extends StatelessWidget {
  const _Unpainted();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(color: context.palette.sunken.withValues(alpha: .86)),
    child: const Diorama(scene: EmptyState.quiet, alive: false),
  );
}

class _CountryClipper extends CustomClipper<Path> {
  const _CountryClipper({required Listenable frames, required this.path}) : super(reclip: frames);

  final Path Function() path;

  @override
  Path getClip(Size size) => path();

  @override
  bool shouldReclip(_CountryClipper old) => true;
}

/// The ridge, in the colour of the page, like a cut through paper.
class _RidgePainter extends CustomPainter {
  const _RidgePainter({
    required Listenable frames,
    required this.ridge,
    required this.arrivals,
    required this.color,
  }) : super(repaint: frames);

  final RidgeLine Function() ridge;
  final Map<Side, double> Function() arrivals;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = ridge();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.miter
      ..color = color;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (final MapEntry(key: side, value: away) in arrivals().entries) {
      canvas.drawPath(
        line.line(side: side, away: away),
        pen..strokeWidth = lerp(4, 2, clamp01(away / 60)),
      );
    }
    canvas
      ..drawPath(line.line(), pen..strokeWidth = 4)
      ..restore();
  }

  @override
  bool shouldRepaint(_RidgePainter old) => true;
}
