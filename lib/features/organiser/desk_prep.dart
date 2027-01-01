import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../common/samples.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import 'departures.dart';
import 'desk_entries.dart';
import 'text_action.dart';

/// The list for the store room: what one batch needs on its first morning,
/// added up over every booking.
class PrepList extends StatelessWidget {
  const PrepList(this.departure, {required this.prep, super.key});

  final Departure departure;
  final Prep prep;

  void _share(BuildContext context) => Outside.share(
    context,
    [
      '${departure.trek.name}, ${departure.dates}',
      '${Format.plural(prep.people, 'person', 'people')} booked in the app',
      if (prep.rucksacks > 0) '${Format.plural(prep.rucksacks, 'rucksack')} to carry',
      if (prep.rides > 0) '${Format.plural(prep.rides, 'seat')} in the vehicle',
      for (final (:item, :count) in prep.gear) '$count × ${item.name}',
      if (departure.batch.offlineSeats > 0)
        'Not counted: ${Format.plural(departure.batch.offlineSeats, 'seat')} sold outside the app',
      '',
      sampleTripNote,
    ].join('\n'),
    subject: 'To get ready for ${departure.trek.name}',
  );

  @override
  Widget build(BuildContext context) {
    final outside = departure.batch.offlineSeats;
    return Panel(
      // The word at the top is taller than it looks.
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  departure.batch.isOver ? 'What it took' : 'To get ready',
                  style: Type.heading.ink(context),
                ),
              ),
              if (!prep.isNothing && !departure.batch.isOver)
                TextAction(label: 'Share', onTap: () => _share(context))
              else
                const SizedBox(height: 46),
            ],
          ),
          const SizedBox(height: 4),
          if (prep.isNothing)
            Text(
              prep.people == 0
                  ? 'Nobody is booked in the app.'
                  : 'Nobody asked for transport, a porter or gear.',
              style: Type.body.soft(context),
            )
          else ...[
            Wrap(
              spacing: 30,
              runSpacing: 14,
              children: [
                _Sum(prep.people, prep.people == 1 ? 'person' : 'people'),
                if (prep.rucksacks > 0)
                  _Sum(
                    prep.rucksacks,
                    prep.rucksacks == 1 ? 'rucksack to carry' : 'rucksacks to carry',
                    icon: Icons.backpack_outlined,
                  ),
                if (prep.rides > 0)
                  _Sum(prep.rides, 'by vehicle', icon: Icons.directions_car_outlined),
              ],
            ),
            if (prep.gear.isNotEmpty) ...[
              Divider(height: 29, thickness: 1, color: context.palette.line),
              for (final (:item, :count) in prep.gear)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 26),
                        child: Text('$count', style: Type.figure(18).ink(context)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(item.name, style: Type.small.ink(context))),
                    ],
                  ),
                ),
            ],
          ],
          if (outside > 0) ...[
            const SizedBox(height: 12),
            Text(
              'Not counted: ${Format.plural(outside, 'seat')} you sold outside the app.',
              style: Type.small.soft(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.count, this.label, {this.icon});

  final int count;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RollingNumber(count, style: Type.figure(30).ink(context)),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: context.palette.inkSoft),
              const SizedBox(width: 5),
            ],
            Flexible(child: Text(label, style: Type.small.soft(context))),
          ],
        ),
      ],
    ),
  );
}
