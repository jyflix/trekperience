import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/landmarks.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/type.dart';
import 'checkpost.dart';

enum BoardTone {
  /// Closed or restricted.
  stop(Color(0xFFC22A35), Colors.white),

  /// Papers are asked for.
  ask(Color(0xFFFFC426), Color(0xFF1C1500)),

  /// No barrier. Cream like the barrier and not green: that the road is open
  /// says nothing about the mountain.
  free(Color(0xFFF7F0DF), Color(0xFF1C2A33));

  const BoardTone(this.paint, this.ink);

  final Color paint, ink;
}

class CheckPostPainter extends CustomPainter {
  CheckPostPainter(this.motion, {required this.light, required this.board, required this.tone})
    : super(repaint: motion);

  final CheckPostMotion motion;
  final Light light;
  final String board;
  final BoardTone tone;

  late final _words = TextPainter(
    text: TextSpan(
      text: board,
      style: Type.smallStrong.copyWith(color: tone.ink, fontSize: 13, height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  static const _red = Color(0xFFCF2F3A);
  static const _cream = Color(0xFFF7F0DF);
  static const _forest = Color(0xFF2F6B4A);

  /// The ground the post stands on, measured from the bottom.
  static const ground = 27.0;

  @override
  void paint(Canvas canvas, Size size) {
    final g = size.height - ground;
    final pivot = Offset(size.width - 126, g - 37);
    final long = math.min(size.width * .53, 232.0);
    _hut(canvas, Offset(size.width - 62, g));
    _walker(canvas, size, g, pivot.dx - long);
    _fork(canvas, Offset(pivot.dx - long + 8, g));
    _barrier(canvas, pivot, long, g);
  }

  // ---------------------------------------------------------------- the hut

  void _hut(Canvas canvas, Offset foot) {
    const w = 92.0, h = 62.0;
    final wall = Rect.fromLTWH(foot.dx - w / 2, foot.dy - h, w, h + 14);
    Paint fill(Color c) => Paint()..color = c;
    // Lit from the side the sun is on.
    final bright = light.side < 0;
    canvas
      ..drawRect(wall, fill(light.lit(_cream)))
      ..drawRect(
        Rect.fromLTWH(bright ? wall.right - 26 : wall.left, wall.top, 26, wall.height),
        fill(light.shaded(_cream).withValues(alpha: .55)),
      )
      ..drawRect(Rect.fromLTWH(wall.left, foot.dy - 19, w, 33), fill(light.flat(_forest)));
    // Window and door.
    final glass = Rect.fromLTWH(wall.left + 13, wall.top + 15, 24, 19);
    final warm = Color.lerp(
      light.flat(const Color(0xFF3B5566)),
      const Color(0xFFFFC766),
      light.night,
    )!;
    canvas
      ..drawRect(glass.inflate(2.5), fill(light.flat(_forest)))
      ..drawRect(glass, fill(warm))
      ..drawLine(glass.topCenter, glass.bottomCenter, _stroke(light.flat(_forest), 1.6))
      ..drawLine(glass.centerLeft, glass.centerRight, _stroke(light.flat(_forest), 1.6));
    final door = Rect.fromLTWH(wall.right - 37, wall.top + 15, 22, h - 1);
    canvas
      ..drawRect(door, fill(light.flat(_forest)))
      ..drawRect(door.deflate(3.2), fill(light.shaded(_forest)))
      ..drawCircle(
        door.centerRight.translate(-5.6, 2),
        1.5,
        fill(light.lit(const Color(0xFFD9B45A))),
      );
    // A tin roof with a deep overhang.
    final roof = Path()
      ..moveTo(wall.left - 11, wall.top + 5)
      ..lineTo(wall.left + 9, wall.top - 21)
      ..lineTo(wall.right - 5, wall.top - 21)
      ..lineTo(wall.right + 13, wall.top + 5)
      ..close();
    canvas
      ..drawPath(roof, fill(light.lit(const Color(0xFFA8483E))))
      ..save()
      ..clipPath(roof);
    for (var i = 0; i < 13; i++) {
      final x = wall.left + 2 + i * 8.0;
      canvas.drawLine(
        Offset(x + 3, wall.top - 22),
        Offset(x - 4, wall.top + 6),
        _stroke(light.shaded(const Color(0xFFA8483E)).withValues(alpha: .6), 1.2),
      );
    }
    canvas
      ..restore()
      ..drawRect(
        Rect.fromLTRB(wall.left - 11, wall.top + 4, wall.right + 13, wall.top + 7.4),
        fill(light.shaded(const Color(0xFF7C342D))),
      );
  }

  // ------------------------------------------------------------ the barrier

  void _fork(Canvas canvas, Offset foot) {
    final wood = _stroke(light.flat(const Color(0xFF6A4A34)), 6);
    canvas
      ..drawLine(foot.translate(0, 8), foot.translate(0, -31), wood)
      ..drawLine(foot.translate(0, -30), foot.translate(-6.5, -41), wood..strokeWidth = 4)
      ..drawLine(foot.translate(0, -30), foot.translate(6.5, -41), wood);
  }

  void _barrier(Canvas canvas, Offset pivot, double long, double ground) {
    final post = Paint()..color = light.flat(const Color(0xFF6A4A34));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(pivot.dx - 7, pivot.dy - 12, pivot.dx + 7, ground + 10),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      post,
    );

    final turn = motion.boom.value * 1.36;
    const thick = 10.0, short = 30.0;
    final pole = RRect.fromRectAndRadius(
      Rect.fromLTRB(-long, -thick / 2, short, thick / 2),
      const Radius.circular(4),
    );
    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(turn)
      ..drawRRect(pole, Paint()..color = light.lit(_cream))
      ..save()
      ..clipRRect(pole);
    final red = Paint()..color = light.lit(_red);
    for (var x = -long + 2; x < short; x += 40) {
      canvas.drawPath(
        Path()
          ..moveTo(x + 6, -thick / 2)
          ..lineTo(x + 26, -thick / 2)
          ..lineTo(x + 20, thick / 2)
          ..lineTo(x, thick / 2)
          ..close(),
        red,
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(-long, 1.4, short, thick / 2),
        Paint()..color = const Color(0xFF14202A).withValues(alpha: .22),
      )
      ..restore();
    // A drum of stones balances it.
    final drum = RRect.fromRectAndRadius(
      const Rect.fromLTRB(20, -13, 42, 15),
      const Radius.circular(4),
    );
    canvas
      ..drawRRect(drum, Paint()..color = light.flat(const Color(0xFF49606E)))
      ..drawRect(
        const Rect.fromLTRB(20, -4, 42, -1.6),
        Paint()..color = light.shaded(const Color(0xFF49606E)),
      )
      ..drawRect(
        const Rect.fromLTRB(20, 5, 42, 7.4),
        Paint()..color = light.shaded(const Color(0xFF49606E)),
      )
      ..drawCircle(Offset.zero, 4.6, Paint()..color = light.lit(const Color(0xFFB9C3C9)))
      ..drawCircle(Offset.zero, 1.8, Paint()..color = light.shaded(const Color(0xFF49606E)))
      ..restore();

    // The ring the board hangs from, wherever the pole has carried it.
    final arm = -long * .5;
    final ring = pivot + Offset(math.cos(turn) * arm, math.sin(turn) * arm);
    _board(canvas, ring);
  }

  void _board(Canvas canvas, Offset ring) {
    final plate = Rect.fromLTWH(-_words.width / 2 - 11, 17, _words.width + 22, _words.height + 14);
    final shape = RRect.fromRectAndRadius(plate, const Radius.circular(5));
    final wire = _stroke(light.flat(const Color(0xFF2B3A44)), 1.5);
    // The further up, the less room between board and post: lean out a little.
    canvas
      ..save()
      ..translate(ring.dx, ring.dy)
      ..rotate(motion.swing.value)
      ..drawLine(const Offset(0, 4), plate.topLeft.translate(9, 2), wire)
      ..drawLine(const Offset(0, 4), plate.topRight.translate(-9, 2), wire)
      ..drawRRect(
        shape.shift(const Offset(1.4, 2)),
        Paint()..color = const Color(0xFF0A131A).withValues(alpha: .35),
      )
      ..drawRRect(shape, Paint()..color = Color.lerp(tone.paint, light.flat(tone.paint), .35)!)
      ..drawRRect(shape.deflate(2.6), _stroke(tone.ink.withValues(alpha: .55), 1));
    _words.paint(canvas, Offset(-_words.width / 2, plate.center.dy - _words.height / 2));
    canvas.restore();
  }

  // ------------------------------------------------------------- the walker

  void _walker(Canvas canvas, Size size, double ground, double tip) {
    if (!motion.isHere) return;
    final wait = math.max(26.0, tip - 21);
    final x = lerp(wait, size.width + 10, clamp01(motion.walked));
    final back = motion.walked < 0 ? motion.walked * 180 : 0.0;
    canvas
      ..save()
      ..translate(x + back, ground + 5);
    Landmarks.trekker(canvas, light, Offset.zero, 55, motion.stride);
    canvas.restore();
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  @override
  bool shouldRepaint(CheckPostPainter old) =>
      old.motion != motion ||
      old.board != board ||
      old.tone != tone ||
      old.light.hour != light.hour;
}
