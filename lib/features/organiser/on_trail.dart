import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/ascend.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/roster.dart';
import 'departures.dart';

/// A group that is out right now: where they are in the plan, who leads them,
/// and the one call an organiser makes in the morning.
class OnTrailCard extends ConsumerWidget {
  const OnTrailCard({required this.departure, required this.onOpen, super.key});

  final Departure departure;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = departure.batch, trek = departure.trek, leader = departure.leader;
    final day = batch.dayNumberOn(ref.watch(todayProvider));
    final roster = ref.watch(rosterProvider(batch.id));
    final present = roster.where((entry) => entry.checkedIn).length;
    // The plan only fits when the batch keeps to it.
    final plan = day != null && trek.itinerary.length == batch.days
        ? trek.itinerary[day - 1]
        : null;
    return Panel(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 58,
                height: 70,
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: StoneBorder(foot: 9)),
                  child: Diorama(scene: trek.scene, alive: false),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SnugText(trek.name, lines: null, style: Type.heading.ink(context)),
                    const SizedBox(height: 3),
                    Text(
                      day == null
                          ? 'Was due back on ${Format.day(batch.end)}'
                          : day == batch.days
                          ? 'Day $day of ${batch.days}, home today'
                          : 'Day $day of ${batch.days}, home on ${Format.day(batch.end)}',
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint, size: 22),
            ],
          ),
          const SizedBox(height: 16),
          DayTrack(days: batch.days, today: day ?? batch.days + 1),
          if (plan != null) ...[
            const SizedBox(height: 8),
            Text(
              plan.km > 0 ? '${plan.title}, ${Format.km(plan.km)}' : plan.title,
              style: Type.small.ink(context),
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, thickness: 1, color: context.palette.line),
          const SizedBox(height: 10),
          if (leader == null)
            Text('Nobody is leading this batch.', style: Type.small.soft(context))
          else
            Row(
              children: [
                Avatar(initials: leader.initials, role: leader.role, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${leader.firstName} leads', style: Type.smallStrong.ink(context)),
                      const SizedBox(height: 1),
                      Text(
                        roster.isEmpty
                            ? 'Nobody booked in the app'
                            : '$present of ${roster.length} checked in',
                        style: Type.small.soft(context),
                      ),
                    ],
                  ),
                ),
                if (leader.phone.isNotEmpty)
                  RoundAction(
                    icon: Icons.call_outlined,
                    label: 'Call ${leader.name}',
                    onPressed: () => Outside.call(context, leader.phone),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The days of a batch as stops on a road. The sun stands on today.
class DayTrack extends StatelessWidget {
  const DayTrack({required this.days, required this.today, super.key});

  final int days;

  /// From 1. Past the last day when everyone should be home.
  final int today;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Reveal(
      builder: (context, t) => CustomPaint(
        size: const Size(double.infinity, 20),
        painter: _TrackPainter(days, today, t, context.palette),
      ),
    ),
  );
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.days, this.today, this.t, this.c);

  final int days, today;
  final double t;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 9.0;
    final wide = size.width - pad * 2;
    Offset at(double u) => Offset(pad + wide * u, 10 + math.sin(u * math.pi * 2 + .6) * 3);
    Path road(double to) {
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 1; i <= 40; i++) {
        path.lineTo(at(to * i / 40).dx, at(to * i / 40).dy);
      }
      return path;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    // Half a step past this morning's start: they are on their way.
    final gone = (days <= 1 ? 1.0 : ((today - .5) / days).clamp(0.0, 1.0)) * t;
    canvas
      ..drawPath(road(1), pen..color = c.line)
      ..drawPath(road(gone), pen..color = c.ink);
    for (var stop = 0; stop <= days; stop++) {
      final u = stop / days, spot = at(u);
      canvas
        ..drawCircle(spot, 4.5, Paint()..color = c.surface)
        ..drawCircle(spot, 3, Paint()..color = u <= gone ? c.ink : c.inkFaint);
    }
    canvas
      ..drawCircle(at(gone), 9, Paint()..color = c.surface)
      ..drawCircle(at(gone), 7, Paint()..color = c.sun);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.t != t || old.today != today || old.days != days || old.c != c;
}
