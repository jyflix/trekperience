import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/word_cache.dart';
import '../../core/util/format.dart';
import 'climb_shape.dart';
import 'walk_plan.dart';

/// The climb as the ridge where the map meets the page. Drag along it to walk.
class RouteProfile extends ConsumerStatefulWidget {
  const RouteProfile({
    required this.plan,
    required this.km,
    required this.onKm,
    required this.onStep,
    required this.seed,
    required this.height,
    super.key,
  });

  final WalkPlan plan;
  final ValueListenable<double> km;

  /// A finger put the walker here.
  final ValueChanged<double> onKm;

  /// To the next place or the one before, for people who cannot drag.
  final ValueChanged<int> onStep;
  final int seed;

  final double height;

  @override
  ConsumerState<RouteProfile> createState() => _RouteProfileState();
}

class _RouteProfileState extends ConsumerState<RouteProfile> {
  final _words = WordCache();
  ClimbShape? _shape;
  int _stop = 0;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  ClimbShape _shapeFor(Size size) {
    final now = _shape;
    if (now != null && now.size == size && now.plan == widget.plan) return now;
    return _shape = ClimbShape(widget.plan, size, head: 44, foot: 8, seed: widget.seed);
  }

  void _to(double x, ClimbShape shape) {
    final km = shape.km(x);
    final stop = stretchAt(widget.plan, km);
    if (stop != _stop) Haptics.tick();
    _stop = stop;
    widget.onKm(km);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final feet = ref.feet;
    final plan = widget.plan;
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, box) {
          final shape = _shapeFor(box.biggest);
          return ValueListenableBuilder(
            valueListenable: widget.km,
            builder: (context, km, painted) {
              final i = stretchAt(plan, km);
              final atEnd = km >= plan.km - .001;
              return Semantics(
                container: true,
                slider: true,
                label: 'Walk along the route',
                value:
                    '${Format.km(km)} of ${Format.km(plan.km)}, at '
                    '${Format.altitude(plan.altitudeAt(km), feet: feet)}',
                increasedValue: atEnd ? null : plan.stops[i + 1].name,
                decreasedValue: km <= 0 ? null : plan.stops[km > plan.stops[i].km ? i : i - 1].name,
                onIncrease: atEnd ? null : () => widget.onStep(1),
                onDecrease: km <= 0 ? null : () => widget.onStep(-1),
                child: painted,
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) => _to(d.localPosition.dx, shape),
              onHorizontalDragStart: (d) => _to(d.localPosition.dx, shape),
              onHorizontalDragUpdate: (d) => _to(d.localPosition.dx, shape),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: box.biggest,
                  painter: _ProfilePainter(
                    shape: shape,
                    km: widget.km,
                    palette: c,
                    feet: feet,
                    scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                    words: _words,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Which stretch between two stops someone is on after [km], by the stop it
/// begins at.
int stretchAt(WalkPlan plan, double km) {
  final stops = plan.stops;
  for (var i = stops.length - 2; i > 0; i--) {
    if (km >= stops[i].km - .0005) return i;
  }
  return 0;
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.shape,
    required this.km,
    required this.palette,
    required this.feet,
    required this.scaler,
    required this.words,
  }) : super(repaint: km);

  final ClimbShape shape;
  final ValueListenable<double> km;
  final Palette palette;
  final bool feet;
  final TextScaler scaler;
  final WordCache words;

  @override
  void paint(Canvas canvas, Size size) {
    final at = shape.at(km.value);
    final c = palette;
    canvas.drawPath(shape.hill, Paint()..color = c.surface);

    // The stretch in hand, and everything behind.
    final i = stretchAt(shape.plan, km.value);
    final from = shape.x(shape.plan.stops[i].km), to = shape.x(shape.plan.stops[i + 1].km);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(from, 0, to, size.height))
      ..drawPath(
        shape.hill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.sun.withValues(alpha: .6), c.sun.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      )
      ..restore();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(shape.line, pen..color = c.ink.withValues(alpha: .85))
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, at.dx, size.height))
      ..drawPath(
        shape.line,
        pen
          ..strokeWidth = 5.4
          ..color = c.night ? c.ground : c.ink,
      )
      ..drawPath(
        shape.line,
        pen
          ..strokeWidth = 3
          ..color = c.sun,
      )
      ..restore();
    for (final stop in shape.plan.stops) {
      canvas.drawCircle(shape.at(stop.km), 2.6, Paint()..color = c.ink);
    }
    canvas
      ..drawCircle(at, 9.5, Paint()..color = const Color(0xFF14202A))
      ..drawCircle(at, 7, Paint()..color = c.sun);

    final height = words.of(
      Format.altitude(shape.plan.altitudeAt(km.value), feet: feet),
      Type.figure(17).tint(c.ink),
      scaler: scaler,
    );
    final box = Rect.fromLTWH(
      (at.dx - height.width / 2 - 9).clamp(8, size.width - height.width - 26),
      at.dy - 16 - height.height - 11,
      height.width + 18,
      height.height + 9,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(8)),
      Paint()..color = c.surface,
    );
    height.paint(canvas, box.topLeft + const Offset(9, 4.5));
  }

  @override
  bool shouldRepaint(_ProfilePainter old) =>
      old.shape != shape || old.palette != palette || old.feet != feet || old.scaler != scaler;
}
