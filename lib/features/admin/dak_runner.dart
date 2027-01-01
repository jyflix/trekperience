import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A dak runner, the way the post used to cross the hills: red pagri, khaki
/// tunic, and the mailbag on a staff with bells that told the next hut to get
/// ready.
///
/// Drawn standing on the origin, running to the right. [turns] is how far
/// through the running step they are; [size] is the height.
void paintDakRunner(Canvas canvas, {required double turns, double size = 56}) {
  const khaki = Color(0xFFC79A5B), khakiFar = Color(0xFF9C7440);
  const skin = Color(0xFF7A4A2B), skinFar = Color(0xFF5F3820);
  const pagri = Color(0xFFC8102E), canvasBag = Color(0xFFE9DCC0), ink = Color(0xFF22303A);

  final step = turns * 2 * math.pi;
  Paint limb(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = color;

  canvas
    ..save()
    ..scale(size / 60)
    ..translate(0, -2 - 3.2 * math.sin(step).abs());
  const hip = Offset(0, -25);
  final neck = hip + Offset(math.sin(.24) * 19, -math.cos(.24) * 19);

  // The knee folds while a leg swings forward and is nearly straight while it
  // pushes back.
  void leg(double phase, Color cloth, Color foot) {
    final thigh = .16 + .78 * math.sin(phase);
    final shin = thigh - .22 - 1.25 * math.max(0, math.cos(phase));
    final knee = hip + Offset(math.sin(thigh), math.cos(thigh)) * 12.5;
    final ankle = knee + Offset(math.sin(shin), math.cos(shin)) * 11.5;
    canvas
      ..drawPath(
        Path()
          ..moveTo(hip.dx, hip.dy)
          ..lineTo(knee.dx, knee.dy)
          ..lineTo(ankle.dx, ankle.dy),
        limb(cloth, 5),
      )
      ..drawLine(
        ankle,
        ankle + Offset(math.cos(shin) * 4.4, -math.sin(shin) * 4.4),
        limb(foot, 3.4),
      );
  }

  void arm(double swing, Color sleeve, Color hand) {
    final shoulder = neck + const Offset(-.5, 3.5);
    final elbow = shoulder + Offset(math.sin(swing), math.cos(swing)) * 8;
    final wrist = elbow + Offset(math.sin(swing + 1.5), math.cos(swing + 1.5)) * 7;
    canvas
      ..drawLine(shoulder, elbow, limb(sleeve, 4))
      ..drawLine(elbow, wrist, limb(hand, 3));
  }

  leg(step + math.pi, const Color(0xFF3A4A55), skinFar);
  arm(.9 * math.sin(step + math.pi) * -1, khakiFar, skinFar);

  // The staff over the shoulder, and the bag that swings behind.
  final grip = neck + const Offset(9.5, 7.5);
  final tip = neck + const Offset(-20, -5.5);
  canvas.drawLine(grip + const Offset(7, 3.2), tip, limb(const Color(0xFF6B4A2A), 2));
  final sway = .28 * math.sin(step * 2 + .7);
  canvas
    ..save()
    ..translate(tip.dx + 1.5, tip.dy)
    ..rotate(sway)
    ..drawRRect(
      RRect.fromLTRBR(-7, 2, 7, 17, const Radius.circular(3.5)),
      Paint()..color = canvasBag,
    )
    ..drawPath(
      Path()
        ..moveTo(-7, 5.5)
        ..quadraticBezierTo(0, 12.5, 7, 5.5),
      limb(const Color(0xFF9C8660), 1.3),
    )
    ..drawCircle(const Offset(0, 9.2), 1.5, Paint()..color = pagri)
    ..restore();
  for (var i = 0; i < 2; i++) {
    final shake = math.sin(step * 4 + i * 2) * .9;
    canvas.drawCircle(
      grip + Offset(4.0 + i * 3.4, 4.6 + i * 1.5 + shake),
      1.7,
      Paint()..color = const Color(0xFFFFC426),
    );
  }

  leg(step, ink, skin);

  // Tunic and sash.
  canvas
    ..drawLine(hip + const Offset(0, .5), neck + const Offset(-.6, 3), limb(khaki, 10))
    ..drawLine(hip + const Offset(-4.6, -3.4), hip + const Offset(5.2, -2), limb(pagri, 2.6))
    ..drawLine(neck, neck + const Offset(1.4, -3), limb(skin, 4));

  // Head, pagri, and its tail in the wind.
  final head = neck + const Offset(2.6, -6.6);
  canvas
    ..drawCircle(head, 4.9, Paint()..color = skin)
    ..drawPath(
      Path()
        ..moveTo(head.dx - 4, head.dy - 2.6)
        ..quadraticBezierTo(
          head.dx - 10,
          head.dy - 3 + 1.6 * math.sin(step * 2),
          head.dx - 14,
          head.dy + 1 + 2.4 * math.sin(step * 2 + 1),
        ),
      limb(pagri, 2.8),
    )
    ..drawOval(
      Rect.fromCenter(center: head + const Offset(-.4, -3.4), width: 13, height: 7.4),
      Paint()..color = pagri,
    )
    ..drawArc(
      Rect.fromCenter(center: head + const Offset(-.4, -2.4), width: 11, height: 5),
      math.pi * 1.1,
      math.pi * .8,
      false,
      limb(const Color(0xFFE8556B), 1.1),
    );

  // The near arm holds the staff.
  final shoulder = neck + const Offset(-.5, 3.5);
  final elbow = shoulder + const Offset(3.4, 7.4);
  canvas
    ..drawLine(shoulder, elbow, limb(khaki, 4.4))
    ..drawLine(elbow, grip, limb(skin, 3.2))
    ..restore();
}

/// The letter that is left at a door. Drawn around the origin.
void paintLetter(Canvas canvas, {double width = 24}) {
  final box = Rect.fromCenter(center: Offset.zero, width: width, height: width * .68);
  final edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * .06
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF7A6A4A);
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(width * .09)),
      Paint()..color = const Color(0xFFFFFBEF),
    )
    ..drawRRect(RRect.fromRectAndRadius(box, Radius.circular(width * .09)), edge)
    ..drawPath(
      Path()
        ..moveTo(box.left, box.top + width * .03)
        ..lineTo(0, box.height * .12)
        ..lineTo(box.right, box.top + width * .03),
      edge,
    )
    ..drawCircle(Offset(0, box.height * .1), width * .1, Paint()..color = const Color(0xFFC8102E));
}
