import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show CustomPainter;

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import 'climb_world.dart';

/// Paints the slope of the welcome and everyone on it.
///
/// Everything it needs to know is how far the climb has come. The light is the
/// light of that hour, so the lamps go out and the snow turns gold by itself.
class ClimbPainter extends CustomPainter {
  ClimbPainter({required this.world, required this.climb, required this.hourAt, this.time})
    : super(repaint: Listenable.merge([climb, time]));

  final ClimbWorld world;

  /// 0 at the village to 3 at the summit.
  final ValueListenable<double> climb;
  final double Function(double climb) hourAt;

  /// Seconds, for smoke and lanterns. Null holds them still.
  final ValueListenable<double>? time;

  static const _rescueGreen = Color(0xFF2E9160);

  @override
  void paint(Canvas canvas, Size size) {
    final u = climb.value;
    final now = time?.value ?? 0;
    final light = Light.at(hourAt(u));
    final snow = light.shaded(Matter.snow);
    final shade = Color.lerp(snow, light.skyTop, .34)!;
    final stand = world.stand(u), foot = world.at(u);

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(stand.dx - foot.dx, stand.dy - foot.dy);
    world.farTrees.paint(canvas, light);
    _village(canvas, light, now);
    _camp(canvas, light, now, behind: true);
    _cairn(canvas, light, now);
    canvas
      ..drawPath(world.slope, Paint()..color = shade)
      ..drawPath(world.brow, Paint()..color = light.lit(Matter.snow))
      ..drawPath(
        world.drifts,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.3
          ..color = light.lit(Matter.snow).withValues(alpha: .20),
      );
    _prints(canvas, light, u);
    _milestones(canvas, light, u);
    _camp(canvas, light, now, behind: false);
    _party(canvas, light, u);
    world.nearTrees.paint(canvas, light);
    canvas.restore();

    _mound(canvas, size, light, u);
  }

  /// The ground at our feet, always dark enough to read white text on.
  void _mound(Canvas canvas, Size size, Light light, double u) {
    final dark = Color.lerp(light.shaded(Matter.snow), const Color(0xFF122B57), .78)!;
    canvas
      ..save()
      ..translate(size.width + u * world.span * ClimbWorld.moundPace, size.height * .775);
    world.moundTrees.paint(canvas, _Dimmed(light).value);
    canvas
      ..drawPath(world.mound, Paint()..color = dark)
      ..restore();
  }

  void _prints(Canvas canvas, Light light, double u) {
    final reach = world.size.width / world.span;
    final path = Path();
    for (final (at, spot) in world.prints) {
      if (at > u - .03) break;
      if (at < u - reach) continue;
      path.addOval(Rect.fromCenter(center: spot, width: 5.2, height: 2.3));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(light.shaded(Matter.snow), light.skyTop, .7)!.withValues(alpha: .8),
    );
  }

  /// A stone at each stop, on our side of the path. Its cap gets painted as you
  /// come up to it.
  void _milestones(Canvas canvas, Light light, double u) {
    final h = world.size.height * .054, w = h * .72;
    for (var stop = 0; stop <= ClimbWorld.last; stop++) {
      final painted = stop == 0 ? 1.0 : smoothstep(stop - .28, stop - .04, u);
      final foot = world.at(stop + .05).translate(0, h * 1.5);
      final box = Rect.fromLTWH(foot.dx - w / 2, foot.dy - h, w, h);
      final stone = Path()
        ..moveTo(box.left, box.bottom)
        ..lineTo(box.left, box.top + w / 2)
        ..arcToPoint(Offset(box.right, box.top + w / 2), radius: Radius.circular(w / 2))
        ..lineTo(box.right, box.bottom)
        ..close();
      canvas
        ..drawPath(
          stone.shift(Offset(w * .08, -h * .012)),
          Paint()..color = light.shaded(const Color(0xFF8D969B)),
        )
        ..drawPath(
          stone,
          Paint()
            ..color = light.flat(
              Color.lerp(const Color(0xFFA3ACB1), const Color(0xFFFBFAF5), painted)!,
            ),
        );
      if (painted > 0) {
        canvas
          ..save()
          ..clipPath(stone)
          ..drawRect(
            Rect.fromLTWH(box.left, box.top, w * painted, h * .42),
            Paint()..color = Color.lerp(light.lit(_cap), _cap, .5)!,
          )
          ..restore();
      }
      // Two lines of writing, and the snow it stands in.
      final ink = Paint()..color = light.shaded(const Color(0xFF14202A)).withValues(alpha: .75);
      canvas
        ..drawRect(
          Rect.fromCenter(center: box.center.translate(0, h * .07), width: w * .5, height: h * .05),
          ink,
        )
        ..drawRect(
          Rect.fromCenter(center: box.center.translate(0, h * .2), width: w * .32, height: h * .05),
          ink,
        )
        ..drawOval(
          Rect.fromCenter(center: foot.translate(0, h * .03), width: w * 1.7, height: h * .16),
          Paint()..color = Color.lerp(light.shaded(Matter.snow), light.lit(Matter.snow), .55)!,
        );
    }
  }

  static const _cap = Color(0xFFFFB81C);

  /// You, and from the camp on the people who walk with you: a leader in front,
  /// a friend behind.
  void _party(Canvas canvas, Light light, double u) {
    final tall = world.size.height * .052;
    void walker(double at, double size, double phase, Color jacket, Color pack, {bool on = true}) {
      final foot = world.at(at).translate(0, 2);
      // Whole strides between stops, so everyone stands still with both feet
      // together when the climb rests.
      final stride = on ? at * math.pi * 12 + phase : 0.0;
      Landmarks.trekker(
        canvas,
        light,
        foot,
        size,
        stride,
        jacket: jacket,
        pack: pack,
        faceRight: false,
      );
    }

    final friend = math.max(1.80, u - .15), leader = math.max(2.06, u + .15);
    walker(
      friend,
      tall * .94,
      0,
      const Color(0xFF2B7FB8),
      const Color(0xFFF07F37),
      on: friend > 1.80,
    );
    // Nobody stands beyond the summit: the leader stops and waits there.
    final top = math.min(leader, 3.0 + .15 * smoothstep(2.85, 3, u));
    walker(top, tall * 1.02, 0, _rescueGreen, const Color(0xFF26323B), on: leader > 2.06);
    walker(u, tall, 0, const Color(0xFFD92F45), const Color(0xFFFFC426));
  }

  void _camp(Canvas canvas, Light light, double now, {required bool behind}) {
    final w = world.size.height * .066;
    for (final (at, down, size, color, far) in const [
      (1.90, -.001, .82, Color(0xFFF07F37), true),
      (2.20, .000, .90, Color(0xFF2B7FB8), true),
      (1.72, .034, 1.10, Color(0xFFFFC426), false),
      (2.34, .046, 1.20, Color(0xFFF07F37), false),
    ]) {
      if (far != behind) continue;
      Landmarks.tent(
        canvas,
        light,
        world.at(at).translate(0, world.size.height * down + 3),
        w * size,
        color,
        now,
      );
    }
  }

  void _village(Canvas canvas, Light light, double now) {
    final unit = world.size.height * .070;
    for (final (at, size, tone, smoke) in const [
      (-.42, .92, Color(0xFFC9B79B), false),
      (-.16, 1.12, Color(0xFFD9CDB8), true),
      (.40, .74, Color(0xFFBFAE95), false),
    ]) {
      _house(canvas, light, world.at(at).translate(0, unit * .10), unit * size, tone, now, smoke);
    }
  }

  /// A house of the upper valleys: stone below, a timber floor above that
  /// stands out a little, and a slate roof under snow.
  void _house(
    Canvas canvas,
    Light light,
    Offset foot,
    double h,
    Color lime,
    double now,
    bool smoke,
  ) {
    final w = h * 1.28;
    Rect box(double l, double t, double r, double b) =>
        Rect.fromLTRB(foot.dx + w * l, foot.dy - h * t, foot.dx + w * r, foot.dy - h * b);
    final timber = const Color(0xFF7C5437);
    canvas
      ..drawRect(box(-.40, .40, .40, -.2), Paint()..color = light.flat(lime))
      ..drawRect(box(.14, .40, .40, -.2), Paint()..color = light.shaded(lime))
      ..drawRect(box(-.47, .74, .47, .38), Paint()..color = light.flat(timber))
      ..drawRect(box(.16, .74, .47, .38), Paint()..color = light.shaded(timber));
    final rail = Paint()
      ..color = light.shaded(const Color(0xFF4A3222))
      ..strokeWidth = math.max(.7, h * .018);
    for (var i = 0; i <= 9; i++) {
      final x = foot.dx + w * lerp(-.47, .47, i / 9);
      canvas.drawLine(Offset(x, foot.dy - h * .50), Offset(x, foot.dy - h * .38), rail);
    }
    canvas.drawLine(
      Offset(foot.dx - w * .47, foot.dy - h * .50),
      Offset(foot.dx + w * .47, foot.dy - h * .50),
      rail,
    );

    // Somebody is always up before the walkers, making tea.
    final lamp = clamp01(light.night * 1.3);
    final pane = Color.lerp(light.shaded(const Color(0xFF3A4852)), const Color(0xFFFFC965), lamp)!;
    for (final window in [
      box(-.30, .68, -.18, .53),
      box(-.06, .68, .06, .53),
      box(-.28, .28, -.14, .08),
    ]) {
      if (lamp > .05) {
        final c = window.center;
        canvas.drawCircle(
          c,
          h * .46,
          Paint()
            ..shader = Gradient.radial(c, h * .46, [
              const Color(0xFFFFB84D).withValues(alpha: .34 * lamp),
              const Color(0x00FFB84D),
            ]),
        );
      }
      canvas.drawRect(window, Paint()..color = pane);
    }

    final eave = Path()
      ..addPolygon([
        Offset(foot.dx - w * .58, foot.dy - h * .70),
        Offset(foot.dx - w * .30, foot.dy - h * 1.06),
        Offset(foot.dx + w * .34, foot.dy - h * 1.06),
        Offset(foot.dx + w * .58, foot.dy - h * .70),
      ], true);
    final snow = Path()
      ..addPolygon([
        Offset(foot.dx - w * .56, foot.dy - h * .745),
        Offset(foot.dx - w * .31, foot.dy - h * 1.10),
        Offset(foot.dx + w * .35, foot.dy - h * 1.10),
        Offset(foot.dx + w * .56, foot.dy - h * .745),
      ], true);
    canvas
      ..drawPath(eave, Paint()..color = light.shaded(const Color(0xFF56636E)))
      ..drawPath(snow, Paint()..color = light.flat(Matter.snow));

    if (smoke) _smoke(canvas, light, foot.translate(w * .2, -h * 1.1), h, now);
  }

  void _smoke(Canvas canvas, Light light, Offset from, double h, double now) {
    final puff = light.lit(Matter.snow);
    for (var i = 0; i < 7; i++) {
      final t = ((now * .11 + i / 7) % 1);
      final sway = math.sin(t * 5 + i) * h * .10 - t * h * .55;
      canvas.drawCircle(
        from.translate(sway, -t * h * 1.9),
        h * lerp(.05, .24, t),
        Paint()
          ..color = puff.withValues(alpha: .26 * math.sin(t * math.pi))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .05),
      );
    }
  }

  /// Stones piled by everyone who got here before, with a pole of flags.
  void _cairn(Canvas canvas, Light light, double now) {
    final h = world.size.height * .034;
    final foot = world.at(3.30).translate(0, 4);
    final top = foot.translate(0, -h * 3.1);
    canvas.drawLine(
      foot,
      top,
      Paint()
        ..strokeWidth = h * .09
        ..strokeCap = StrokeCap.round
        ..color = light.shaded(Matter.wood),
    );
    for (final to in [world.at(3.62).translate(0, 2), world.at(3.02).translate(0, -h * .1)]) {
      Landmarks.prayerFlags(canvas, light, top, to, flag: h * .46, time: now, sag: .14);
    }
    for (final (dx, dy, w, tone) in const [
      (-.46, 0.0, .72, Color(0xFF8E98A4)),
      (.34, 0.0, .78, Color(0xFF7C8793)),
      (-.08, .30, .74, Color(0xFF98A2AD)),
      (.06, .58, .52, Color(0xFF7F8A96)),
      (.02, .82, .32, Color(0xFF949EA9)),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: foot.translate(h * dx, -h * (dy + .14)),
          width: h * w,
          height: h * .36,
        ),
        Paint()..color = light.flat(tone),
      );
    }
  }

  @override
  bool shouldRepaint(ClimbPainter old) => old.world != world || old.climb != climb;
}

/// The trees beside us are silhouettes: they stand in our own shadow.
class _Dimmed {
  const _Dimmed(this.light);

  final Light light;

  Light get value => Light.at(lerp(light.hour, 4.2, .55));
}
