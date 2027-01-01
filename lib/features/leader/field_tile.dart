import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';

/// One tool as a large plate: a small drawing of how far it has come, its name
/// and the same in words. Yellow when it is what the day asks for now.
class FieldTile extends StatelessWidget {
  const FieldTile({
    required this.title,
    required this.state,
    required this.sign,
    required this.onTap,
    this.isDue = false,
    super.key,
  });

  final String title, state;
  final FieldSign sign;
  final VoidCallback onTap;
  final bool isDue;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ink = isDue ? c.onSun : c.ink;
    return Pressable(
      onTap: onTap,
      depth: .03,
      label: '$title${isDue ? ', due now' : ''}. $state',
      focusRadius: Corners.cardAll,
      child: AnimatedContainer(
        duration: Motion.reduced(context) ? Duration.zero : Motion.base,
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: isDue ? c.sun : c.surface, borderRadius: Corners.cardAll),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 64,
              width: double.infinity,
              child: Reveal(
                builder: (_, t) => CustomPaint(
                  painter: _SignPainter(sign, t, ink: ink, faint: ink.withValues(alpha: .2)),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(title, style: Type.heading.copyWith(color: ink)),
            const SizedBox(height: 2),
            Text(state, style: Type.small.copyWith(color: isDue ? c.onSun : c.inkSoft)),
          ],
        ),
      ),
    );
  }
}

/// A drawing that says how far something has come.
sealed class FieldSign {
  const FieldSign();

  /// Draws it, from nothing at [t] 0 to how things stand at 1.
  void paint(Canvas canvas, Size size, double t, Color ink, Color faint);

  /// Two that are equal need not be drawn again.
  Object get state;
}

enum StoneState { bare, painted, flagged }

/// Everyone as a small milestone, painted once they have been checked.
class StonesSign extends FieldSign {
  const StonesSign(this.people);

  final List<StoneState> people;

  @override
  Object get state => people.map((one) => one.index).join();

  @override
  void paint(Canvas canvas, Size size, double t, Color ink, Color faint) {
    if (people.isEmpty) return;
    final rows = people.length > 6 ? 2 : 1;
    final across = (people.length / rows).ceil();
    final room = size.width / math.max(across, 5), high = size.height / rows;
    final width = math.min(room - 3, (high - 5) / 1.3).clamp(6.0, 26.0);
    final height = width * 1.3;
    for (final (i, one) in people.indexed) {
      final left = (i % across) * (width + 4);
      final top = size.height - (rows - i ~/ across) * (height + 4) + 4;
      final face = Rect.fromLTWH(left, top, width, height);
      final stone = const StoneBorder(foot: 2).getOuterPath(face);
      // One brush goes along the row.
      final mine = (t * (people.length + 2) - i).clamp(0.0, 1.0);
      canvas.drawPath(stone, Paint()..color = faint);
      if (one == StoneState.bare || mine == 0) continue;
      canvas
        ..save()
        ..clipPath(stone)
        ..drawRect(face, Paint()..color = StonePaint.white.withValues(alpha: mine))
        ..drawRect(
          Rect.fromLTWH(left, top, width * mine, height * .42),
          Paint()..color = one == StoneState.flagged ? Palette.day.danger : Role.leader.cap,
        )
        ..restore()
        ..drawPath(
          stone,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = faint,
        );
    }
  }
}

/// The ring of the last count, open where somebody was missing.
class RingSign extends FieldSign {
  const RingSign({required this.total, required this.missing});

  final int total, missing;

  @override
  Object get state => (total, missing);

  @override
  void paint(Canvas canvas, Size size, double t, Color ink, Color faint) {
    final radius = size.height / 2 - 5;
    final centre = Offset(radius + 5, size.height / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(
      centre,
      radius,
      pen
        ..color = faint
        ..strokeWidth = 3,
    );
    if (total == 0) return;
    final share = (total - missing) / total;
    if (share > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -math.pi / 2,
        math.pi * 2 * share * t,
        false,
        pen
          ..color = missing == 0 ? Role.leader.cap : Palette.day.warn
          ..strokeWidth = 7,
      );
    }
    final number = TextPainter(
      text: TextSpan(
        text: '${((total - missing) * t).round()}',
        style: Type.figure(30).copyWith(color: ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number
      ..paint(canvas, centre - Offset(number.width / 2, number.height / 2))
      ..dispose();
  }
}

/// The scanner's stone window, filled as far as people are in.
class PassSign extends FieldSign {
  const PassSign(this.share);

  final double share;

  @override
  Object get state => share;

  @override
  void paint(Canvas canvas, Size size, double t, Color ink, Color faint) {
    final face = Rect.fromLTWH(3, 3, size.height * .76, size.height - 6);
    final stone = const StoneBorder(foot: 6).getOuterPath(face);
    final level = face.bottom - face.height * share * t;
    canvas
      ..drawPath(stone, Paint()..color = faint)
      ..save()
      ..clipPath(stone)
      ..drawRect(
        Rect.fromLTRB(face.left, level, face.right, face.bottom),
        Paint()..color = Role.leader.cap,
      )
      ..restore()
      ..drawPath(
        stone,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = ink,
      );
  }
}

/// A clock at tomorrow's start, or without hands while nobody has set it.
class ClockSign extends FieldSign {
  const ClockSign(this.start);

  final DateTime? start;

  @override
  Object get state => start ?? 0;

  @override
  void paint(Canvas canvas, Size size, double t, Color ink, Color faint) {
    final radius = size.height / 2 - 3;
    final centre = Offset(radius + 3, size.height / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(centre, radius, Paint()..color = faint);
    Offset on(double turn, double reach) =>
        centre + Offset(math.sin(turn * math.pi * 2), -math.cos(turn * math.pi * 2)) * reach;
    for (var hour = 0; hour < 12; hour++) {
      canvas.drawLine(
        on(hour / 12, radius * .86),
        on(hour / 12, radius * (hour % 3 == 0 ? .68 : .78)),
        pen
          ..color = ink.withValues(alpha: .6)
          ..strokeWidth = 2,
      );
    }
    final at = start;
    if (at == null) return;
    final minutes = (at.hour * 60 + at.minute) * t;
    canvas
      ..drawLine(
        centre,
        on(minutes / 720, radius * .46),
        pen
          ..color = ink
          ..strokeWidth = 5,
      )
      ..drawLine(centre, on(minutes / 60, radius * .7), pen..strokeWidth = 3);
  }
}

class _SignPainter extends CustomPainter {
  _SignPainter(this.sign, this.t, {required this.ink, required this.faint});

  final FieldSign sign;
  final double t;
  final Color ink, faint;

  @override
  void paint(Canvas canvas, Size size) => sign.paint(canvas, size, t, ink, faint);

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.t != t || old.ink != ink || old.sign.state != sign.state;
}
