import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'trek_status.dart';

/// A group that leaves soon, and its trek.
typedef Departure = ({Trek trek, OpenDate date});

/// The next dates with a seat, each trek once, soonest first.
final departuresSoonProvider = Provider<List<Departure>>((ref) {
  final all = [
    for (final trek in ref.watch(liveTreksProvider))
      if (ref.watch(openDatesProvider(trek.id)).firstOrNull case final date?)
        (trek: trek, date: date),
  ]..sort((a, b) => a.date.batch.start.compareTo(b.date.batch.start));
  return all;
});

/// For a member without a trip: somewhere to start, and who leaves next.
class FindATrek extends ConsumerWidget {
  const FindATrek({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soon = ref.watch(departuresSoonProvider).take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        SunButton(label: 'Find a trek', onPressed: () => context.go(Routes.explore)),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Ask which one suits me',
          icon: Icons.alt_route_rounded,
          expand: true,
          onPressed: () => context.push(Routes.match),
        ),
        if (soon.isNotEmpty) ...[
          const SectionTitle('Leaves soon'),
          for (final (i, departure) in soon.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
            DepartureRow(departure),
          ],
        ],
      ],
    );
  }
}

/// One line of the board: the day, where to, and what is left.
class DepartureRow extends StatelessWidget {
  const DepartureRow(this.departure, {super.key});

  final Departure departure;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (:trek, :date) = departure;
    final few = date.seats <= fewSeats;
    final seats = '${Format.plural(date.seats, 'seat')} left';
    final facts = '${Format.days(trek.days)}, ${Format.inr(date.batch.priceInr)}';
    final left = Tag(seats, tone: few ? Tone.warn : Tone.plain);
    final isBelow = hasLargeLetters(context);
    final warning = (shutNote(trek) ?? avalancheNote(trek, date.batch.start.month))?.text;
    return Pressable(
      onTap: () => context.push(Routes.trek(trek.id)),
      depth: .012,
      label:
          '${Format.day(date.batch.start)}, ${trek.name}, ${[?warning, facts, seats].join(', ')}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${date.batch.start.day}',
                      style: Type.figure(30).ink(context).copyWith(height: 1),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Format.monthShort(date.batch.start.month),
                      style: Type.smallStrong.soft(context).copyWith(height: 1.1),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SnugText(trek.name, lines: isBelow ? null : 1, style: Type.heading.ink(context)),
                  const SizedBox(height: 2),
                  Text(facts, style: Type.small.soft(context)),
                  if (warning != null) Text(warning, style: Type.smallStrong.tint(c.warn)),
                  if (isBelow) ...[const SizedBox(height: 7), left],
                ],
              ),
            ),
            if (!isBelow) ...[const SizedBox(width: 10), left],
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 22),
          ],
        ),
      ),
    );
  }
}
