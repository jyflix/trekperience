import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/catalog/safety_data.dart';
import 'climb_painter.dart';
import 'walk_plan.dart';

/// One day of the walk, beside the trail that leads down the page.
///
/// Its stone is bare until the walker gets there. Then the cap is painted and
/// the day lights up.
class DayEntry extends ConsumerWidget {
  const DayEntry({
    required this.day,
    required this.index,
    required this.spot,
    required this.onTap,
    super.key,
  });

  final WalkDay day;
  final int index;
  final ValueListenable<WalkSpot> spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    return ListenableBuilder(
      listenable: spot,
      builder: (context, body) => _Lit(
        lit: spot.value.day == index,
        reached: spot.value.day >= index,
        number: day.plan.day,
        onTap: onTap,
        body: body!,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(day.plan.title, style: Type.heading.ink(context))),
          _Figures(day),
          if (day.plan.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            HeightText(day.plan.note, style: Type.body.soft(context)),
          ],
          const SizedBox(height: 10),
          _line(context, Icons.bedtime_outlined, _night(ref), c.inkSoft),
          if (day.isBigJump) ...[const SizedBox(height: 10), _BigJump(day)],
        ],
      ),
    );
  }

  String _night(WidgetRef ref) {
    final height = ref.altitude(day.isLast ? day.endM : day.plan.toM);
    final place = day.bed == null ? height : '${day.bed}, $height';
    return day.isLast ? 'Ends at $place' : 'Night at $place';
  }

  Widget _line(BuildContext context, IconData icon, String text, Color color) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Icon(day.isLast ? Icons.flag_outlined : icon, size: 17, color: color),
      ),
      const SizedBox(width: 7),
      Expanded(child: Text(text, style: Type.smallStrong.tint(color))),
    ],
  );
}

/// How far, how long, how high.
class _Figures extends ConsumerWidget {
  const _Figures(this.day);

  final WalkDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = day.plan;
    final hours = plan.hours == plan.hours.roundToDouble()
        ? '${plan.hours.round()}'
        : plan.hours.toStringAsFixed(1);
    final feet = ref.feet;
    String m(int metres) => Format.count(Format.altitudeValue(metres, feet: feet));
    final unit = feet ? 'ft' : 'm';
    final parts = [
      if (day.isOnFoot) (Format.km(plan.km), null),
      if (plan.hours > 0) ('$hours h', day.isOnFoot ? 'about' : 'on the road'),
      if (plan.fromM != day.endM)
        ('${m(plan.fromM)} to ${m(day.endM)} $unit', null)
      else if (day.isOnFoot)
        ('From ${m(plan.fromM)} $unit', null),
      if (day.goesOver)
        ('${m(day.topM)} $unit', 'up to')
      else if (day.goesUnder)
        ('${m(day.lowM)} $unit', 'down to'),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          for (final (value, word) in parts)
            Text.rich(
              TextSpan(
                children: [
                  if (word != null && word != 'on the road')
                    TextSpan(text: '$word ', style: Type.small.soft(context)),
                  TextSpan(text: value),
                  if (word == 'on the road')
                    TextSpan(text: ' $word', style: Type.small.soft(context)),
                ],
              ),
              style: Type.figure(17, weight: 620).ink(context),
            ),
        ],
      ),
    );
  }
}

/// A night a good deal higher than the last.
class _BigJump extends ConsumerWidget {
  const _BigJump(this.day);

  final WalkDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    return Pressable(
      onTap: () => context.push(Routes.altitudeCheck),
      depth: .015,
      focusRadius: Corners.controlAll,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(color: c.warnWash, borderRadius: Corners.controlAll),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.trending_up_rounded, size: 20, color: c.warn),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You sleep ${ref.altitude(day.gainM)} higher than last night',
                    style: Type.smallStrong.tint(c.warn),
                  ),
                  const SizedBox(height: 3),
                  HeightText(Safety.acclimatise.first.text, style: Type.small.ink(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The stone, the trail and the light around a day.
class _Lit extends StatelessWidget {
  const _Lit({
    required this.lit,
    required this.reached,
    required this.number,
    required this.onTap,
    required this.body,
  });

  final bool lit;
  final bool reached;
  final int number;
  final VoidCallback onTap;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .012,
      selected: lit,
      focusRadius: Corners.cardAll,
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(12, 14, 16, 18),
        decoration: BoxDecoration(
          color: lit ? c.surface : c.surface.withValues(alpha: 0),
          borderRadius: Corners.cardAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RoadStone(
              cap: c.sun,
              unpainted: !reached,
              width: 34,
              planted: false,
              capShare: .34,
              seed: number,
              child: Text('$number', style: Type.figure(20, weight: 700).tint(StonePaint.ink)),
            ),
            const SizedBox(width: 14),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// The footpath between the stones of two days.
class DayGap extends StatelessWidget {
  const DayGap({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 20, child: CustomPaint(painter: _Steps(context.palette.inkFaint)));
}

class _Steps extends CustomPainter {
  _Steps(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: .7);
    for (var i = 0; i < 3; i++) {
      final side = i.isEven ? -3.2 : 3.2;
      canvas
        ..save()
        ..translate(29 + side, size.height * (i + .5) / 3)
        ..rotate(side * .03)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 3.4, height: math.min(6.4, size.height / 3)),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Steps old) => old.color != color;
}
