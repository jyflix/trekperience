import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import 'departures.dart';
import 'seat_stone.dart';

/// The batches of the coming weeks as stones along one road. The brush goes
/// down the line when it comes into view and leaves each as painted as it is
/// sold, so the thin ones stand out before any number is read.
class SeasonStones extends StatelessWidget {
  const SeasonStones({
    required this.departures,
    required this.onOpen,
    this.more,
    this.onMore,
    super.key,
  });

  final List<Departure> departures;
  final ValueChanged<Departure> onOpen;

  /// What waits past the last stone, such as "9 more later".
  final String? more;
  final VoidCallback? onMore;

  static const _step = 96.0, _stone = 62.0, _top = 8.0;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.35,
    child: Reveal(
      duration: const Duration(milliseconds: 1900),
      curve: Curves.linear,
      builder: (context, t) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: Space.sideOf(context) - 6),
        child: CustomPaint(
          painter: _Road(
            context.palette,
            at: _top + SeatStone.heightFor(_stone) + 2,
            t: clamp01(t * 1.4),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, d) in departures.indexed)
                _Stop(
                  departure: d,
                  seed: i + 2,
                  // Each stone waits for the one before it to be half done.
                  t: clamp01(t * (1 + departures.length * .22) - i * .22),
                  onTap: () => onOpen(d),
                ),
              if (more case final more?) _More(more, onTap: onMore),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Stop extends StatelessWidget {
  const _Stop({required this.departure, required this.seed, required this.t, required this.onTap});

  final Departure departure;
  final int seed;
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final d = departure;
    final start = Format.range(d.batch.start, d.batch.start);
    return Pressable(
      onTap: onTap,
      depth: .05,
      label:
          '${d.trek.name}, $start, ${d.seatsInWords}'
          '${d.needsLeader ? ', no leader yet' : ''}',
      child: SizedBox(
        width: SeasonStones._step,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, SeasonStones._top, 6, 8),
          child: Column(
            children: [
              SeatStone(
                capacity: d.batch.capacity,
                sold: d.sold,
                outside: d.batch.offlineSeats,
                width: SeasonStones._stone,
                t: Curves.easeOut.transform(t),
                seed: seed,
              ),
              const SizedBox(height: 9),
              Text.rich(
                TextSpan(
                  text: '${d.sold}',
                  style: Type.figure(21).ink(context),
                  children: [
                    TextSpan(
                      text: ' of ${d.batch.capacity}',
                      style: Type.figure(14, weight: 540).soft(context),
                    ),
                  ],
                ),
                maxLines: 1,
              ),
              const SizedBox(height: 5),
              Text(start, style: Type.smallStrong.ink(context), maxLines: 1),
              const SizedBox(height: 1),
              Text(
                d.trek.name,
                style: Type.caption.soft(context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
              if (d.needsLeader) ...[
                const SizedBox(height: 5),
                Text(
                  'No leader',
                  style: Type.caption.tint(c.warn),
                  maxLines: 1,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More(this.label, {required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    depth: .05,
    child: SizedBox(
      width: SeasonStones._step,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, SeasonStones._top, 6, 8),
        child: Column(
          children: [
            SizedBox(
              height: SeatStone.heightFor(SeasonStones._stone),
              child: Center(
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: context.palette.sunken, shape: BoxShape.circle),
                  child: Icon(Icons.arrow_forward_rounded, size: 21, color: context.palette.ink),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Text(
              label,
              style: Type.smallStrong.soft(context),
              textAlign: TextAlign.center,
              maxLines: 3,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The verge the stones stand on, drawn ahead of the brush.
class _Road extends CustomPainter {
  _Road(this.c, {required this.at, required this.t});

  final Palette c;
  final double at, t;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(-40, at);
    for (var x = -40.0; x <= (size.width + 80) * t - 40; x += 8) {
      path.lineTo(x, at + math.sin(x * .021) * 1.6);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = c.line,
    );
  }

  @override
  bool shouldRepaint(_Road old) => old.t != t || old.c != c || old.at != at;
}
