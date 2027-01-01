import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'milestone_stone.dart';
import 'passport_words.dart';

/// The stones you pass at a height or a distance, along one road. Swipe to
/// follow it.
class StoneRoadside extends ConsumerWidget {
  const StoneRoadside({required this.stones, required this.passport, super.key});

  final List<Milestone> stones;
  final Passport passport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
      child: CustomPaint(
        painter: _RoadPainter(context.palette.line),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final milestone in stones)
              Padding(
                padding: EdgeInsets.only(right: milestone == stones.last ? 0 : 22),
                child: Pressable(
                  onTap: () => openStone(context, milestone, passport),
                  label:
                      '${titleOf(milestone, feet: feet)}. ${captionOf(milestone, passport, feet: feet)}',
                  child: SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(86).clamp(86, 124),
                    child: Column(
                      children: [
                        MilestoneStone(milestone, feet: feet),
                        const SizedBox(height: 12),
                        Text(
                          captionOf(milestone, passport, feet: feet),
                          textAlign: TextAlign.center,
                          style: milestone.unlocked
                              ? Type.caption.ink(context)
                              : Type.caption.soft(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The verge the stones stand on.
class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 76 * 1.3 + 1;
    canvas.drawLine(
      const Offset(-400, y),
      Offset(size.width + 400, y),
      Paint()
        ..color = color
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.color != color;
}

/// All the other stones, standing in rows.
class StoneField extends ConsumerWidget {
  const StoneField({required this.stones, required this.passport, super.key});

  final List<Milestone> stones;
  final Passport passport;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, box) {
      const gap = 14.0;
      final least = MediaQuery.textScalerOf(context).scale(96).clamp(96.0, 140.0);
      final across = math.max(2, ((box.maxWidth + gap) / (least + gap)).floor());
      final width = (box.maxWidth - gap * (across - 1)) / across;
      return Wrap(
        spacing: gap,
        runSpacing: 26,
        children: [
          for (final milestone in stones)
            SizedBox(
              width: width,
              child: Pressable(
                onTap: () => openStone(context, milestone, passport),
                label: '${milestone.title}. ${captionOf(milestone, passport)}',
                child: Column(
                  children: [
                    MilestoneStone(milestone),
                    const SizedBox(height: 12),
                    Text(
                      milestone.title,
                      textAlign: TextAlign.center,
                      style: Type.smallStrong.ink(context),
                    ),
                    Text(
                      captionOf(milestone, passport),
                      textAlign: TextAlign.center,
                      style: Type.caption.soft(context),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Shows one stone close up, being painted as far as it is earned.
Future<void> openStone(BuildContext context, Milestone milestone, Passport passport) =>
    showTrailSheet<void>(
      context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final feet = ref.feet;
          return Column(
            children: [
              Reveal(
                builder: (_, t) => MilestoneStone(milestone, feet: feet, width: 136, painted: t),
              ),
              const SizedBox(height: 20),
              Text(
                titleOf(milestone, feet: feet),
                textAlign: TextAlign.center,
                style: Type.title.ink(context),
              ),
              const SizedBox(height: 6),
              Text(
                detailOf(milestone, feet: feet),
                textAlign: TextAlign.center,
                style: Type.body.soft(context),
              ),
              const SizedBox(height: 14),
              Text(
                milestone.unlocked
                    ? 'Reached on ${Format.date(milestone.unlockedAt!)}'
                    : gapTo(milestone, passport, feet: feet),
                textAlign: TextAlign.center,
                style: Type.bodyStrong.ink(context),
              ),
            ],
          );
        },
      ),
    );
