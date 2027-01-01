import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'person_record.dart';

/// What it would mean for everybody else if [user] became [after]: another
/// role, or a paused account. The store tells the people named here.
List<String> concernsOf(WidgetRef ref, AppUser user, AppUser after) {
  final record = ref.read(personRecordProvider(user.id));
  String name(Batch batch) => ref.read(trekByIdProvider(batch.trekId))?.name ?? 'a trek';
  String first(List<Batch> batches) =>
      '${batches.length == 1 ? '' : 'the first '}on ${Format.day(batches.first.start)}';
  final out = record.onTrail, later = record.leadingLater;
  final onSale = [
    for (final batch in record.selling)
      if (batch.status == BatchStatus.open) batch,
  ];
  final heads = onSale.fold(0, (sum, batch) => sum + ref.read(headsProvider(batch.id)));
  final trips = record.booked;
  return [
    if (user.leadsBatches && !after.leadsBatches) ...[
      if (out != null && out.leaderId == user.id)
        'They are leading ${name(out)} right now and could no longer log health or headcounts.',
      if (later.isNotEmpty)
        '${Format.plural(later.length, 'batch', 'batches')} to come, ${first(later)}, would need '
            'another leader. Whoever organises them is told.',
    ],
    if (user.sellsBatches && !after.sellsBatches) ...[
      if (onSale.isNotEmpty)
        '${Format.plural(onSale.length, 'batch', 'batches')} of theirs would stop selling seats, '
            'and nobody could change them. You could call them off here, one at a time.',
      if (heads > 0)
        '${Format.plural(heads, 'person has', 'people have')} a seat with them and would be told. '
            'Until it is settled, whoever has not set off could cancel for all their money.',
    ],
    if (!user.suspended && after.suspended && trips.isNotEmpty)
      '${trips.length == 1 ? 'Their trip to ${trips.first.trek.name}' : 'Their ${trips.length} trips to come'}, '
          '${first([for (final trip in trips) trip.batch])}, '
          '${trips.length == 1 ? 'stays' : 'stay'} booked. They can cancel, and whoever runs '
          '${trips.length == 1 ? 'the batch' : 'the batches'} is told.',
  ];
}

/// One line with a sign before it, for what a decision brings about.
class SignedLine extends StatelessWidget {
  const SignedLine(
    this.text, {
    required this.icon,
    required this.color,
    this.strong = false,
    super.key,
  });

  /// A loose end to know of before deciding.
  SignedLine.warning(String text, Palette palette, {Key? key})
    : this(text, icon: Icons.warning_amber_rounded, color: palette.warn, strong: true, key: key);

  final String text;
  final IconData icon;
  final Color color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(text, style: (strong ? Type.smallStrong : Type.small).ink(context)),
          ),
        ),
      ],
    ),
  );
}
