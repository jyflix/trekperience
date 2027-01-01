import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import 'packing_plan.dart';

/// The bag on a line of kilos, with the water still to be poured in, against
/// the ten that the lesson on packing says to aim for.
///
/// That advice is for Himalayan treks, so this is shown for those alone.
class WeightLine extends StatelessWidget {
  const WeightLine(this.plan, {super.key});

  final PackPlan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final total = plan.withWaterGrams;
    final over = total > PackPlan.aimGrams;
    final title = plan.carriedGrams == 0
        ? 'Aim for about 10 kg or less'
        : plan.hasBottles
        ? '${weightOf(total)} with two litres of water'
        : '${weightOf(total)} so far, without water';
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Type.heading.ink(context)),
          const SizedBox(height: 3),
          Text(
            plan.carriedGrams == 0
                ? 'With water, and for most Himalayan treks.'
                : 'For most Himalayan treks: about 10 kg or less, with water.'
                      '${over ? ' See what can stay at home.' : ''}',
            style: Type.small.soft(context),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<Offset>(
            tween: Tween(
              end: Offset(plan.carriedGrams.toDouble(), (total - plan.carriedGrams).toDouble()),
            ),
            duration: Motion.reduced(context) ? Duration.zero : Motion.grand,
            curve: Motion.ascend,
            builder: (context, grams, _) => CustomPaint(
              size: Size(double.infinity, 30 * MediaQuery.textScalerOf(context).scale(12) / 12),
              painter: _LinePainter(
                packed: grams.dx,
                water: grams.dy,
                c: c,
                scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// For a bag that a mule or a porter takes: no kilos to worry about, but
/// something else to get right.
class CarriedLine extends StatelessWidget {
  const CarriedLine(this.plan, {super.key});

  final PackPlan plan;

  /// What has to be within reach while the bag is somewhere else, by the thing
  /// on the list.
  static const _atHand = {
    'bottles': 'water',
    'snacks': 'snacks',
    'rain-jacket': 'rain jacket',
    'padded-jacket': 'padded jacket',
    'cap-gloves': 'cap and gloves',
    'sunscreen': 'sunscreen',
    'headlamp': 'headlamp',
    'first-aid': 'your medicines',
    'id-permits': 'ID and permits',
  };

  @override
  Widget build(BuildContext context) {
    final onList = {for (final item in plan.items) item.id};
    final atHand = [
      for (final MapEntry(key: id, value: name) in _atHand.entries)
        if (onList.contains(id)) name,
    ];
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plan.carriedGrams == 0
                ? 'The big bag is carried for you'
                : '${weightOf(plan.carriedGrams)}, and the big bag is carried for you',
            style: Type.heading.ink(context),
          ),
          const SizedBox(height: 3),
          Text(
            'You see it again at camp. Keep in your daypack what you need on the way: '
            '${Format.list(atHand)}.',
            style: Type.small.soft(context),
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.packed, required this.water, required this.c, required this.scaler});

  final double packed, water;
  final Palette c;
  final TextScaler scaler;

  static const _tall = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = math.max(14000.0, (packed + water) * 1.08);
    double x(double grams) => size.width * grams / whole;
    final track = RRect.fromLTRBR(0, 0, size.width, _tall, const Radius.circular(_tall / 2));
    canvas
      ..drawRRect(track, Paint()..color = c.sunken)
      ..save()
      ..clipRRect(track)
      ..drawRect(Rect.fromLTRB(0, 0, x(packed), _tall), Paint()..color = c.ink);
    if (water > 0) {
      final wet = Rect.fromLTRB(x(packed) + 2, 0, x(packed + water), _tall);
      canvas
        ..clipRect(wet)
        ..drawRect(wet, Paint()..color = c.infoWash);
      // Hatched, so that it reads as water without its colour.
      final hatch = Paint()
        ..color = c.info
        ..strokeWidth = 2;
      for (var at = wet.left - _tall; at < wet.right; at += 6) {
        canvas.drawLine(Offset(at, _tall), Offset(at + _tall, 0), hatch);
      }
    }
    canvas.restore();

    final aim = x(PackPlan.aimGrams.toDouble());
    canvas.drawRRect(
      RRect.fromLTRBR(aim - 1.25, -4, aim + 1.25, _tall + 4, const Radius.circular(1.25)),
      Paint()..color = c.ink,
    );
    final label = TextPainter(
      text: TextSpan(
        text: '10 kg',
        style: Type.caption.copyWith(color: c.inkSoft),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    label.paint(canvas, Offset(aim - label.width / 2, _tall + 7));
    label.dispose();
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.packed != packed || old.water != water || old.c != c || old.scaler != scaler;
}
