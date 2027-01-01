import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'seat_stone.dart';

/// One batch in a list: its stone, its dates and who leads.
class DepartureRow extends StatelessWidget {
  const DepartureRow({
    required this.departure,
    required this.onTap,
    this.byDate = false,
    this.seed = 3,
    super.key,
  });

  final Departure departure;
  final VoidCallback onTap;

  /// Puts the date first, for a list in which the trek is always the same.
  final bool byDate;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final d = departure, batch = departure.batch;
    final when = '${Format.day(batch.start)}, ${Format.days(batch.days)}';
    final (title, second) = byDate ? (when, null) : (d.trek.name, when);
    return Pressable(
      onTap: onTap,
      depth: .015,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 3, right: 17),
              child: SeatStone(
                capacity: batch.capacity,
                sold: d.sold,
                outside: batch.offlineSeats,
                width: 44,
                over: batch.isOver,
                seed: seed,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Type.bodyStrong.ink(context)),
                  if (second != null) Text(second, style: Type.small.soft(context)),
                  Text(d.seatsInWords, style: Type.small.soft(context)),
                  const SizedBox(height: 6),
                  _Standing(d),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Who leads, or what is out of the ordinary.
class _Standing extends StatelessWidget {
  const _Standing(this.d);

  final Departure d;

  @override
  Widget build(BuildContext context) => switch (d.batch.status) {
    BatchStatus.open when d.leader == null => const Tag(
      'No leader yet',
      tone: Tone.warn,
      icon: Icons.person_search_outlined,
    ),
    BatchStatus.open => Tag('${d.leader!.firstName} leads', icon: Icons.hiking_rounded),
    BatchStatus.onTrail => Tag(
      d.leader == null ? 'On the trail' : 'On the trail with ${d.leader!.firstName}',
      tone: Tone.good,
      icon: Icons.hiking_rounded,
    ),
    BatchStatus.completed => const Tag('Completed', icon: Icons.check_rounded),
    BatchStatus.cancelled => const Tag(
      'Called off',
      tone: Tone.danger,
      icon: Icons.event_busy_outlined,
    ),
  };
}
