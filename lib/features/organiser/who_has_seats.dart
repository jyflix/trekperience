import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';
import 'departures.dart';

/// The bookings on a batch that still stand.
List<Booking> standingOn(WidgetRef ref, Departure d) => [
  for (final booking in ref.watch(batchBookingsProvider(d.batch.id)))
    if (!booking.isCancelled) booking,
];

/// Everyone a change on a batch concerns, by name, with what they paid. Then
/// those the app cannot reach.
class WhoHasSeats extends StatelessWidget {
  const WhoHasSeats(this.departure, {required this.bookings, super.key});

  final Departure departure;
  final List<Booking> bookings;

  @override
  Widget build(BuildContext context) {
    final outside = departure.batch.offlineSeats;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final booking in bookings)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    booking.heads == 1
                        ? booking.leadName
                        : '${booking.leadName} and ${booking.heads - 1} more',
                    style: Type.small.ink(context),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  Format.inr(booking.fare.total),
                  style: Type.figure(16, weight: 560).ink(context),
                ),
              ],
            ),
          ),
        if (outside > 0) ...[
          const SizedBox(height: 10),
          Text(
            '${Format.plural(outside, 'seat was', 'seats were')} sold outside the app. '
            'Tell those people yourself.',
            style: Type.small.copyWith(color: context.palette.warn),
          ),
        ],
      ],
    );
  }
}
