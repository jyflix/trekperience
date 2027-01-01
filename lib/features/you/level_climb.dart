import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show Noise, clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The ladder of levels as the mountain it is named after: you walk up from
/// the trailhead to where your XP has brought you.
class LevelClimb extends ConsumerWidget {
  const LevelClimb({required this.xp, super.key});

  final int xp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = Level.fromXp(xp);
    final next = level.next;
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Reveal(
              duration: const Duration(milliseconds: 1900),
              builder: (_, t) => RepaintBoundary(
                child: CustomPaint(
                  size: const Size(double.infinity, 176),
                  painter: _ClimbPainter(
                    at: (level.index + (next == null ? 0 : level.progress)) / _rungs * t,
                    line: context.palette.ink,
                    light: _light,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(level.name, style: Type.display.ink(context)),
          const SizedBox(height: 4),
          Text(
            next == null
                ? '${Format.count(xp)} XP. You are at the top.'
                : '${Format.count(xp)} XP. ${Format.count(next - xp)} more to '
                      '“${Level.fromXp(next).name}”.',
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 6),
          Text(
            'Distance, climbing and finishing a trek earn XP. Trail reports, reviews and lessons '
            'add a little.',
            style: Type.small.soft(context),
          ),
        ],
      ),
    );
  }

  /// Steps between the seven levels.
  static const _rungs = 6;
  static final _light = Light.at(7.6);
}

class _ClimbPainter extends CustomPainter {
  const _ClimbPainter({required this.at, required this.line, required this.light});

  /// How far up, 0 to 1.
  final double at;
  final Color line;
  final Light light;

  static final _noise = Noise(23);

  /// Height of the ridge at [u], both as shares.
  static double _ridge(double u) {
    final climb = .10 + .78 * math.pow(u, 1.18);
    final rough = (_noise.layered(u * 7 + 3, octaves: 3) - .5) * .13 * (1 - (u - .5).abs());
    // A short step at each camp to stand on.
    final step = math.sin(u * 6 * 2 * math.pi) * -.017;
    return climb + rough * math.sin(math.pi * clamp01(u * 1.02)) + step;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const head = 30.0, left = 10.0, right = 26.0;
    final tall = size.height - head;
    Offset on(double u) =>
        Offset(lerp(left, size.width - right, u), size.height - tall * _ridge(u));

    const steps = 90;
    final ridge = [for (var i = 0; i <= steps; i++) on(i / steps)];
    final land = Path()..moveTo(0, size.height);
    land.lineTo(0, ridge.first.dy + 5);
    for (final point in ridge) {
      land.lineTo(point.dx, point.dy);
    }
    final last = ridge.last;
    land
      ..lineTo(lerp(last.dx, size.width, .45), last.dy + 17)
      ..lineTo(size.width, last.dy + 46)
      ..lineTo(size.width, size.height)
      ..close();
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          bottomLeft: const Radius.circular(14),
          bottomRight: const Radius.circular(14),
        ),
      )
      ..drawPath(
        land,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              for (final color in const [
                Color(0xFF4F7F4A),
                Color(0xFF7DA65A),
                Color(0xFFB9BD74),
                Color(0xFFBB9470),
                Color(0xFF9D97A4),
                Color(0xFFF4F7FA),
              ])
                light.lit(color, .05),
            ],
            stops: const [0, .22, .42, .6, .78, .98],
          ).createShader(Rect.fromLTRB(0, head, size.width, size.height)),
      );
    _folds(canvas, size, land, ridge);
    canvas.restore();

    _trail(canvas, ridge, 1, line.withValues(alpha: .22), 2);
    if (at > 0) _trail(canvas, ridge, at, line, 3);
    for (var i = 0; i <= LevelClimb._rungs; i++) {
      _flag(canvas, on(i / LevelClimb._rungs), isReached: at >= i / LevelClimb._rungs - .001);
    }
    Landmarks.trekker(canvas, light, on(at) + const Offset(0, 1), 30, at * 60);
  }

  void _trail(Canvas canvas, List<Offset> ridge, double until, Color color, double width) {
    final path = Path()..moveTo(ridge.first.dx, ridge.first.dy);
    final end = until * (ridge.length - 1);
    for (var i = 1; i <= end.floor(); i++) {
      path.lineTo(ridge[i].dx, ridge[i].dy);
    }
    if (end < ridge.length - 1) {
      final tip = Offset.lerp(ridge[end.floor()], ridge[end.floor() + 1], end % 1)!;
      path.lineTo(tip.dx, tip.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = color,
    );
  }

  void _flag(Canvas canvas, Offset foot, {required bool isReached}) {
    const tall = 17.0;
    canvas.drawLine(
      foot,
      foot - const Offset(0, tall),
      Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = isReached ? line : line.withValues(alpha: .35),
    );
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx, foot.dy - tall)
        ..lineTo(foot.dx + 11, foot.dy - tall + 4)
        ..lineTo(foot.dx, foot.dy - tall + 8)
        ..close(),
      Paint()..color = isReached ? const Color(0xFFD92F45) : line.withValues(alpha: .22),
    );
  }

  /// Faces turned away from the morning sun.
  void _folds(Canvas canvas, Size size, Path land, List<Offset> ridge) {
    canvas
      ..save()
      ..clipPath(land);
    final shade = Paint()..color = const Color(0xFF1B2C44).withValues(alpha: .17);
    for (final (u, wide) in const [(.19, .10), (.37, .13), (.56, .15), (.74, .15), (.92, .13)]) {
      final top = ridge[(u * (ridge.length - 1)).round()];
      final w = size.width * wide;
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(top.dx + w * .42, top.dy + (size.height - top.dy) * .30)
          ..lineTo(top.dx + w * .30, top.dy + (size.height - top.dy) * .55)
          ..lineTo(top.dx + w * .95, size.height)
          ..lineTo(top.dx - w * .12, size.height)
          ..lineTo(top.dx + w * .10, top.dy + (size.height - top.dy) * .62)
          ..lineTo(top.dx - w * .06, top.dy + (size.height - top.dy) * .34)
          ..close(),
        shade,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClimbPainter old) => old.at != at || old.line != line;
}
