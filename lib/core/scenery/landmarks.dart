import 'dart:math' as math;
import 'dart:ui';

import 'light.dart';
import 'noise.dart';

/// Small painters for the things people built or stop for. Each takes its own
/// position and size so scenes can place them where they make sense.
abstract final class Landmarks {
  static const flagColors = [
    Color(0xFF2F6FB5), // sky
    Color(0xFFF7F7F2), // air
    Color(0xFFCF3040), // fire
    Color(0xFF2F8C5A), // water
    Color(0xFFF2BD2C), // earth
  ];

  /// A line of prayer flags in their traditional order: blue, white, red,
  /// green, yellow.
  static void prayerFlags(
    Canvas canvas,
    Light light,
    Offset a,
    Offset b, {
    required double flag,
    required double time,
    double sag = .2,
  }) {
    final span = (b - a).distance;
    Offset on(double t) =>
        Offset.lerp(a, b, t)! + Offset(0, math.sin(t * math.pi) * span * sag);
    final line = Path()..moveTo(a.dx, a.dy);
    for (var i = 1; i <= 20; i++) {
      final p = on(i / 20);
      line.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.7, flag * .07)
        ..color = light.shaded(Matter.wood),
    );
    final count = (span / (flag * 1.25)).floor().clamp(3, 40);
    for (var i = 0; i < count; i++) {
      final t = (i + .5) / count;
      final p = on(t);
      final q = on(t + .8 / count);
      final gust =
          math.sin(time * 2.6 + i * .9) * .5 +
          math.sin(time * 4.1 + i * 1.7) * .25;
      final swing = Offset(flag * .34 * gust, flag * (.98 - .1 * gust.abs()));
      final path = Path()
        ..moveTo(p.dx, p.dy)
        ..lineTo(q.dx, q.dy)
        ..quadraticBezierTo(
          q.dx + swing.dx * .2,
          q.dy + swing.dy * .5,
          q.dx + swing.dx,
          q.dy + swing.dy,
        )
        ..lineTo(p.dx + swing.dx * .9, p.dy + swing.dy)
        ..quadraticBezierTo(
          p.dx + swing.dx * .15,
          p.dy + swing.dy * .5,
          p.dx,
          p.dy,
        );
      final c = flagColors[i % flagColors.length];
      canvas.drawPath(
        path,
        Paint()
          ..color = Color.lerp(light.flat(c), light.lit(c), .5 + gust * .5)!,
      );
    }
  }

  static void tent(
    Canvas canvas,
    Light light,
    Offset foot,
    double w,
    Color color,
    double time,
  ) {
    final h = w * .58;
    final dome = Path()
      ..moveTo(foot.dx - w / 2, foot.dy)
      ..cubicTo(
        foot.dx - w * .42,
        foot.dy - h * .9,
        foot.dx - w * .16,
        foot.dy - h,
        foot.dx,
        foot.dy - h,
      )
      ..cubicTo(
        foot.dx + w * .16,
        foot.dy - h,
        foot.dx + w * .42,
        foot.dy - h * .9,
        foot.dx + w / 2,
        foot.dy,
      )
      ..close();
    if (light.night > .25) {
      final glow = light.night * (.55 + .06 * math.sin(time * 2.2 + foot.dx));
      canvas.drawCircle(
        foot.translate(0, -h * .3),
        w * 1.5,
        Paint()
          ..shader = Gradient.radial(foot.translate(0, -h * .3), w * 1.5, [
            const Color(0xFFFFB84D).withValues(alpha: glow * .5),
            const Color(0x00FFB84D),
          ]),
      );
    }
    final lantern = Color.lerp(
      light.lit(color),
      const Color(0xFFFFB347),
      light.night * .75,
    )!;
    canvas.drawPath(dome, Paint()..color = lantern);
    final shade = Path()
      ..moveTo(foot.dx, foot.dy - h)
      ..cubicTo(
        foot.dx + w * .16,
        foot.dy - h,
        foot.dx + w * .42,
        foot.dy - h * .9,
        foot.dx + w / 2,
        foot.dy,
      )
      ..lineTo(foot.dx + w * .16, foot.dy)
      ..quadraticBezierTo(
        foot.dx + w * .13,
        foot.dy - h * .6,
        foot.dx,
        foot.dy - h,
      )
      ..close();
    canvas.drawPath(
      shade,
      Paint()..color = light.shaded(color).withValues(alpha: .55),
    );
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - w * .03, foot.dy - h * .72)
        ..quadraticBezierTo(
          foot.dx - w * .2,
          foot.dy - h * .3,
          foot.dx - w * .19,
          foot.dy,
        )
        ..lineTo(foot.dx + w * .09, foot.dy)
        ..quadraticBezierTo(
          foot.dx + w * .06,
          foot.dy - h * .4,
          foot.dx - w * .03,
          foot.dy - h * .72,
        ),
      Paint()
        ..color = light.shaded(const Color(0xFF3A3F47)).withValues(alpha: .55),
    );
  }

  /// A hill fort wall following the plateau between [l] and [r].
  static void fort(
    Canvas canvas,
    Light light,
    double Function(double x) ground,
    double l,
    double r,
    double unit,
    Color stone,
    double depth,
    double time,
  ) {
    final wall = Path();
    final h = unit * 1.15;
    final step = unit * .62;
    wall.moveTo(l, ground(l) + unit);
    var x = l;
    var up = true;
    while (x < r) {
      final y = ground(x) - h + (up ? 0 : unit * .3);
      wall
        ..lineTo(x, y)
        ..lineTo(math.min(x + step, r), y);
      x += step;
      up = !up;
    }
    wall
      ..lineTo(r, ground(r) + unit)
      ..close();
    canvas.drawPath(wall, Paint()..color = light.flat(stone, depth));
    for (final (bx, scale) in [(l, 1.0), (r, .9), (lerp(l, r, .42), 1.25)]) {
      final w = unit * 1.7 * scale, bh = unit * 2.1 * scale;
      final g = ground(bx) + unit * .6;
      final bastion = Path()
        ..moveTo(bx - w * .58, g)
        ..lineTo(bx - w * .46, g - bh)
        ..lineTo(bx + w * .46, g - bh)
        ..lineTo(bx + w * .58, g)
        ..close();
      canvas.drawPath(bastion, Paint()..color = light.lit(stone, depth));
      canvas.drawPath(
        Path()
          ..moveTo(bx + w * .05, g)
          ..lineTo(bx + w * .05, g - bh)
          ..lineTo(bx + w * .46, g - bh)
          ..lineTo(bx + w * .58, g)
          ..close(),
        Paint()..color = light.shaded(stone, depth).withValues(alpha: .7),
      );
    }
    final px = lerp(l, r, .42);
    final base = ground(px) - unit * 2;
    final tip = base - unit * 3.1;
    canvas.drawLine(
      Offset(px, base),
      Offset(px, tip),
      Paint()
        ..color = light.lit(const Color(0xFFC9B79A), depth)
        ..strokeWidth = math.max(1, unit * .16),
    );
    final wave = math.sin(time * 3) * unit * .18;
    canvas.drawPath(
      Path()
        ..moveTo(px, tip)
        ..quadraticBezierTo(
          px + unit * 1.1,
          tip + wave,
          px + unit * 2.3,
          tip + unit * .28 + wave,
        )
        ..lineTo(px + unit * 1.5, tip + unit * .62)
        ..lineTo(px + unit * 2.2, tip + unit * 1.05 - wave)
        ..quadraticBezierTo(
          px + unit,
          tip + unit * 1.1 - wave,
          px,
          tip + unit * 1.12,
        )
        ..close(),
      Paint()..color = light.lit(const Color(0xFFF08A24), depth * .6),
    );
  }

  /// White, red-banded, stepped up a hillside.
  static void monastery(
    Canvas canvas,
    Light light,
    Offset foot,
    double w,
    double depth,
  ) {
    void block(
      double dx,
      double dy,
      double bw,
      double bh, {
      bool gold = false,
    }) {
      final x = foot.dx + dx * w, y = foot.dy + dy * w;
      final p = Path()
        ..moveTo(x - bw * w / 2, y)
        ..lineTo(x - bw * w * .46, y - bh * w)
        ..lineTo(x + bw * w * .46, y - bh * w)
        ..lineTo(x + bw * w / 2, y)
        ..close();
      canvas.drawPath(p, Paint()..color = light.lit(Matter.lime, depth));
      canvas.drawRect(
        Rect.fromLTWH(x - bw * w * .48, y - bh * w, bw * w * .96, bh * w * .2),
        Paint()..color = light.flat(Matter.maroon, depth),
      );
      canvas.drawPath(
        Path()
          ..moveTo(x + bw * w * .1, y)
          ..lineTo(x + bw * w * .1, y - bh * w * .8)
          ..lineTo(x + bw * w * .47, y - bh * w * .8)
          ..lineTo(x + bw * w / 2, y)
          ..close(),
        Paint()..color = light.shaded(Matter.lime, depth).withValues(alpha: .6),
      );
      final window = Paint()
        ..color = Color.lerp(
          light.shaded(const Color(0xFF33261F), depth),
          const Color(0xFFFFC766),
          light.night * .9,
        )!;
      final cols = (bw / .09).floor();
      for (var c = 0; c < cols; c++) {
        for (var r = 0; r < (bh / .13).floor(); r++) {
          canvas.drawRect(
            Rect.fromLTWH(
              x - bw * w * .38 + c * bw * w * .76 / cols,
              y - bh * w * .66 + r * w * .1,
              w * .028,
              w * .042,
            ),
            window,
          );
        }
      }
      if (gold) {
        canvas.drawPath(
          Path()
            ..moveTo(x - bw * w * .32, y - bh * w)
            ..lineTo(x, y - bh * w - w * .09)
            ..lineTo(x + bw * w * .32, y - bh * w)
            ..close(),
          Paint()..color = light.lit(const Color(0xFFF0B429), depth * .6),
        );
      }
    }

    block(.06, -.34, .30, .2, gold: true);
    block(-.16, -.18, .36, .22);
    block(.26, -.14, .34, .2);
    block(0, 0, .74, .2);
    block(.46, .04, .22, .13);
  }

  /// A whitewashed chorten with its stepped base, dome and gilt spire.
  static void chorten(Canvas canvas, Light light, Offset foot, double h) {
    final white = Paint()..color = light.lit(Matter.lime);
    final shade = Paint()
      ..color = light.shaded(Matter.lime).withValues(alpha: .55);
    Rect r(double w, double b, double t) => Rect.fromLTRB(
      foot.dx - w * h / 2,
      foot.dy - t * h,
      foot.dx + w * h / 2,
      foot.dy - b * h,
    );
    for (final s in [(.62, 0.0, .14), (.5, .14, .24), (.4, .24, .32)]) {
      canvas.drawRect(r(s.$1, s.$2, s.$3), white);
    }
    final dome = Path()
      ..moveTo(foot.dx - h * .15, foot.dy - h * .32)
      ..cubicTo(
        foot.dx - h * .24,
        foot.dy - h * .46,
        foot.dx - h * .17,
        foot.dy - h * .6,
        foot.dx,
        foot.dy - h * .6,
      )
      ..cubicTo(
        foot.dx + h * .17,
        foot.dy - h * .6,
        foot.dx + h * .24,
        foot.dy - h * .46,
        foot.dx + h * .15,
        foot.dy - h * .32,
      )
      ..close();
    canvas
      ..drawPath(dome, white)
      ..save()
      ..clipRect(
        Rect.fromLTRB(foot.dx + h * .04, foot.dy - h, foot.dx + h, foot.dy),
      )
      ..drawPath(dome, shade)
      ..drawRect(r(.62, 0, .14), shade)
      ..drawRect(r(.5, .14, .24), shade)
      ..restore()
      ..drawRect(r(.14, .6, .66), Paint()..color = light.flat(Matter.maroon))
      ..drawPath(
        Path()
          ..moveTo(foot.dx - h * .05, foot.dy - h * .66)
          ..lineTo(foot.dx, foot.dy - h * .96)
          ..lineTo(foot.dx + h * .05, foot.dy - h * .66)
          ..close(),
        Paint()..color = light.lit(const Color(0xFFF0B429)),
      );
  }

  /// A stone shrine with a curved tower and a low hall, as at Tungnath.
  static void temple(
    Canvas canvas,
    Light light,
    Offset foot,
    double h,
    double time,
  ) {
    const stone = Color(0xFFB4A78F);
    Path curve(double inset) => Path()
      ..moveTo(foot.dx - h * (.21 - inset), foot.dy)
      ..lineTo(foot.dx - h * (.21 - inset), foot.dy - h * .30)
      ..cubicTo(
        foot.dx - h * (.20 - inset),
        foot.dy - h * .52,
        foot.dx - h * (.15 - inset * .6),
        foot.dy - h * .66,
        foot.dx - h * .075,
        foot.dy - h * .76,
      )
      ..lineTo(foot.dx + h * .075, foot.dy - h * .76)
      ..cubicTo(
        foot.dx + h * (.15 - inset * .6),
        foot.dy - h * .66,
        foot.dx + h * (.20 - inset),
        foot.dy - h * .52,
        foot.dx + h * (.21 - inset),
        foot.dy - h * .30,
      )
      ..lineTo(foot.dx + h * (.21 - inset), foot.dy)
      ..close();
    final tower = curve(0);
    final hall = Path()
      ..moveTo(foot.dx - h * .68, foot.dy)
      ..lineTo(foot.dx - h * .68, foot.dy - h * .20)
      ..lineTo(foot.dx - h * .44, foot.dy - h * .34)
      ..lineTo(foot.dx - h * .17, foot.dy - h * .20)
      ..lineTo(foot.dx - h * .17, foot.dy)
      ..close();
    final course = Paint()
      ..color = light.shaded(stone).withValues(alpha: .5)
      ..strokeWidth = math.max(.5, h * .008);
    canvas
      ..drawPath(hall, Paint()..color = light.flat(stone))
      ..drawPath(
        Path()
          ..moveTo(foot.dx - h * .73, foot.dy - h * .18)
          ..lineTo(foot.dx - h * .44, foot.dy - h * .36)
          ..lineTo(foot.dx - h * .14, foot.dy - h * .18)
          ..lineTo(foot.dx - h * .17, foot.dy - h * .23)
          ..lineTo(foot.dx - h * .44, foot.dy - h * .40)
          ..lineTo(foot.dx - h * .70, foot.dy - h * .23)
          ..close(),
        Paint()..color = light.shaded(const Color(0xFF6E6A66)),
      )
      ..drawRect(
        Rect.fromLTWH(foot.dx - h * .495, foot.dy - h * .15, h * .10, h * .15),
        Paint()
          ..color = Color.lerp(
            light.shaded(const Color(0xFF3A2A20)),
            const Color(0xFFFFC766),
            light.night,
          )!,
      )
      ..drawPath(tower, Paint()..color = light.lit(stone))
      ..save()
      ..clipPath(tower);
    for (var i = 1; i < 11; i++) {
      final y = foot.dy - h * .07 * i;
      canvas.drawLine(
        Offset(foot.dx - h * .25, y),
        Offset(foot.dx + h * .25, y),
        course,
      );
    }
    canvas
      ..drawPath(
        curve(.13),
        Paint()
          ..color = light.lit(const Color(0xFFC9BCA3)).withValues(alpha: .7),
      )
      ..drawRect(
        Rect.fromLTRB(foot.dx + h * .05, foot.dy - h, foot.dx + h, foot.dy),
        Paint()..color = light.shaded(stone).withValues(alpha: .55),
      )
      ..restore()
      // The small timber pavilion that caps Garhwali towers.
      ..drawRect(
        Rect.fromLTWH(foot.dx - h * .09, foot.dy - h * .84, h * .18, h * .08),
        Paint()..color = light.flat(Matter.wood),
      )
      ..drawPath(
        Path()
          ..moveTo(foot.dx - h * .15, foot.dy - h * .84)
          ..lineTo(foot.dx, foot.dy - h * .95)
          ..lineTo(foot.dx + h * .15, foot.dy - h * .84)
          ..close(),
        Paint()..color = light.shaded(const Color(0xFF6E6A66)),
      );
    final tip = foot.translate(0, -h * 1.2);
    canvas.drawLine(
      foot.translate(0, -h * .93),
      tip,
      Paint()
        ..color = light.flat(const Color(0xFFD9A93A))
        ..strokeWidth = math.max(.8, h * .014),
    );
    final wave = math.sin(time * 3.2) * h * .018;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..quadraticBezierTo(
          tip.dx + h * .1,
          tip.dy + wave,
          tip.dx + h * .22,
          tip.dy + h * .05 + wave,
        )
        ..lineTo(tip.dx, tip.dy + h * .1)
        ..close(),
      Paint()..color = light.lit(const Color(0xFFF08A24)),
    );
  }

  /// Living roots trained across a stream, one span above the other.
  static void rootBridge(
    Canvas canvas,
    Light light,
    Offset a,
    Offset b,
    double unit,
    Noise n,
  ) {
    final bark = light.flat(const Color(0xFF6B543D));
    final dark = light.shaded(const Color(0xFF4A3A2B));
    final span = (b - a).distance;
    Offset on(double t, double lift) =>
        Offset.lerp(a, b, t)! +
        Offset(0, -math.sin(t * math.pi) * span * .07 - lift);
    Path strand(double lift, double wobble, int seed) {
      final p = Path()..moveTo(on(0, lift).dx, on(0, lift).dy);
      for (var i = 1; i <= 24; i++) {
        final o = on(i / 24, lift + math.sin(i * 1.3 + seed) * wobble);
        p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var s = 0; s < 4; s++) {
      canvas.drawPath(
        strand(s * unit * .12, unit * .1, s * 7),
        pen
          ..color = s.isEven ? dark : bark
          ..strokeWidth = unit * (.34 - s * .05),
      );
    }
    for (var i = 1; i < 18; i++) {
      final t = i / 18;
      canvas.drawLine(
        on(t, unit * .1),
        on(t + n.range(-.02, .02), unit * 1.25),
        pen
          ..color = bark
          ..strokeWidth = unit * .06,
      );
    }
    canvas.drawPath(
      strand(unit * 1.25, unit * .08, 3),
      pen
        ..color = dark
        ..strokeWidth = unit * .14,
    );
    // Aerial roots hanging beneath.
    for (var i = 2; i < 17; i += 2) {
      final p = on(i / 18, 0);
      final len = unit * n.range(.5, 1.8);
      canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(
            p.dx + n.range(-.2, .2) * unit,
            p.dy + len * .5,
            p.dx + n.range(-.3, .3) * unit,
            p.dy + len,
          ),
        pen
          ..color = bark.withValues(alpha: .8)
          ..strokeWidth = unit * .045,
      );
    }
    for (final (end, dir) in [(a, -1.0), (b, 1.0)]) {
      for (var i = 0; i < 6; i++) {
        canvas.drawPath(
          Path()
            ..moveTo(end.dx, end.dy - unit * .2)
            ..quadraticBezierTo(
              end.dx + dir * unit * (.4 + i * .28),
              end.dy - unit * (.6 - i * .1),
              end.dx + dir * unit * (.5 + i * .5),
              end.dy + unit * (.5 + i * .35),
            ),
          pen
            ..color = i.isEven ? dark : bark
            ..strokeWidth = unit * .2,
        );
      }
    }
  }

  /// A fall of water, with its motion carried by sliding streaks.
  static void waterfall(
    Canvas canvas,
    Light light,
    Offset top,
    double h,
    double w,
    double time,
    double depth,
  ) {
    final foam = light.flat(const Color(0xFFF4FBFF), depth);
    final sheet = Path()
      ..moveTo(top.dx - w * .35, top.dy)
      ..lineTo(top.dx + w * .35, top.dy)
      ..lineTo(top.dx + w * .55, top.dy + h)
      ..lineTo(top.dx - w * .55, top.dy + h)
      ..close();
    canvas
      ..save()
      ..clipPath(sheet)
      ..drawPath(
        sheet,
        Paint()
          ..shader = Gradient.linear(top, top.translate(0, h), [
            foam.withValues(alpha: .9),
            foam.withValues(alpha: .72),
          ]),
      );
    final streak = Paint()
      ..color = light.shaded(Matter.river, depth).withValues(alpha: .5)
      ..strokeWidth = math.max(.6, w * .07)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final x = top.dx + (i / 8 - .5) * w * .9;
      final y = top.dy + ((time * .55 + i * .37) % 1.25 - .2) * h;
      canvas.drawLine(Offset(x, y), Offset(x, y + h * .13), streak);
    }
    canvas.restore();
    final mist = Offset(top.dx, top.dy + h);
    canvas.drawOval(
      Rect.fromCenter(center: mist, width: w * 3.6, height: w * 1.5),
      Paint()
        ..shader = Gradient.radial(mist, w * 1.8, [
          foam.withValues(alpha: .7),
          foam.withValues(alpha: 0),
        ]),
    );
  }

  /// A walker with a pack and a pole. [stride] runs with the distance walked.
  static void trekker(
    Canvas canvas,
    Light light,
    Offset foot,
    double h,
    double stride, {
    Color jacket = const Color(0xFFD92F45),
    Color pack = const Color(0xFFFFC426),
    bool faceRight = true,
  }) {
    final s = math.sin(stride);
    canvas
      ..save()
      ..translate(foot.dx, foot.dy - s.abs() * h * .018);
    if (!faceRight) canvas.scale(-1, 1);
    final leg = Paint()
      ..color = light.flat(const Color(0xFF2C3946))
      ..strokeWidth = h * .11
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final hip = Offset(0, -h * .44);
    for (final d in const [-1.0, 1.0]) {
      final swing = s * d * h * .15;
      final lift = math.max(0, math.cos(stride) * d) * h * .05;
      canvas.drawPath(
        Path()
          ..moveTo(hip.dx, hip.dy)
          ..quadraticBezierTo(
            swing * .4 + h * .05,
            -h * .24 - lift,
            swing,
            -lift,
          ),
        leg
          ..color = light.flat(
            d > 0 ? const Color(0xFF33424F) : const Color(0xFF232E39),
          ),
      );
    }
    // Pack behind, body leaning into the slope.
    canvas
      ..save()
      ..translate(hip.dx, hip.dy)
      ..rotate(.16)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-h * .25, -h * .38, h * .2, h * .35),
          Radius.circular(h * .07),
        ),
        Paint()..color = light.lit(pack),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-h * .1, -h * .38, h * .21, h * .42),
          Radius.circular(h * .09),
        ),
        Paint()..color = light.lit(jacket),
      )
      ..drawCircle(
        Offset(h * .03, -h * .48),
        h * .095,
        Paint()..color = light.lit(const Color(0xFF9A6A4B)),
      )
      ..drawArc(
        Rect.fromCircle(center: Offset(h * .03, -h * .5), radius: h * .105),
        math.pi,
        math.pi,
        true,
        Paint()..color = light.lit(pack),
      );
    final hand = Offset(h * .2 + s * h * .05, -h * .14);
    canvas
      ..drawLine(
        Offset(h * .03, -h * .28),
        hand,
        Paint()
          ..color = light.flat(jacket)
          ..strokeWidth = h * .075
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
    canvas.drawLine(
      Offset(h * .25 + s * h * .05, -h * .56),
      Offset(h * .3 + s * h * .16, 0),
      Paint()
        ..color = light.shaded(const Color(0xFF55606B))
        ..strokeWidth = math.max(.7, h * .025)
        ..strokeCap = StrokeCap.round,
    );
    if (light.night > .5) {
      final lamp = Offset(h * .18, -h * .9);
      canvas.drawPath(
        Path()
          ..moveTo(lamp.dx, lamp.dy)
          ..lineTo(lamp.dx + h * 2, lamp.dy + h * .55)
          ..lineTo(lamp.dx + h * 1.9, lamp.dy + h * 1.1)
          ..close(),
        Paint()
          ..shader = Gradient.linear(lamp, lamp.translate(h * 2, h * .8), [
            const Color(0xFFFFE9AE).withValues(alpha: .55 * light.night),
            const Color(0x00FFE9AE),
          ]),
      );
      canvas.drawCircle(
        lamp,
        h * .045,
        Paint()..color = const Color(0xFFFFF4D0),
      );
    }
    canvas.restore();
  }
}
