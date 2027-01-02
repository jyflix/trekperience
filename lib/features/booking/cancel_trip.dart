import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/open_route.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/expenses.dart';
import '../../domain/domain.dart';
import 'refund_slope.dart';
import 'split_words.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';

/// Whether its owner can still give this trip up.
bool canCancel(Trip trip) =>
    trip.booking.status == BookingStatus.confirmed && trip.batch.status == BatchStatus.open;

/// Shows exactly what comes back today and, after a slide, cancels. Returns the
/// refund, or null when the trip was kept.
Future<int?> showCancelTrip(BuildContext context, Trip trip) async {
  // The row that was tapped is gone with the trip, before the sheet is.
  final above = aboveThePages(context);
  final refund = await showTrailSheet<int>(
    context,
    title: 'Cancel ${trip.trek.name}?',
    builder: (_) => _CancelSheet(trip),
  );
  if (refund != null && above.mounted) {
    showToast(
      above,
      refund == 0
          ? 'Cancelled. It was too close to the start for a refund.'
          : 'Cancelled. ${Format.inr(refund)} goes back by ${payWayWords(trip.booking.paidWith)}, in this demo.',
      icon: Icons.check_rounded,
    );
  }
  return refund;
}

class _CancelSheet extends ConsumerStatefulWidget {
  const _CancelSheet(this.trip);

  final Trip trip;

  @override
  ConsumerState<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends ConsumerState<_CancelSheet> {
  String? _refusal;

  Future<bool> _cancel(int promisedInr) async {
    late final int refund;
    final refusal = refusalOf(() {
      refund = ref
          .read(bookingsProvider.notifier)
          .cancel(widget.trip.booking.id, promisedInr: promisedInr);
    });
    if (refusal != null) {
      // The sheet may have been open since yesterday.
      ref.invalidate(clockProvider);
      setState(() => _refusal = refusal);
      return false;
    }
    closeSheetSoon(context, refund);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.trip.booking;
    final c = context.palette;
    final steps = refundStepsOf(ref, widget.trip);
    final now = steps.first;
    final paid = Format.inr(booking.fare.total);
    // What a seat had cost that was given up before is not in it any more.
    final all = booking.paidInr == booking.fare.total ? 'all you paid' : 'all these seats cost';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RollingNumber(
              now.amountInr,
              prefix: '₹',
              from: booking.fare.total,
              style: Type.figure(46, weight: 700).copyWith(color: c.ink),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          now.percent == 0
              ? 'comes back if you cancel today. '
                    '${booking.heads == 1 ? 'The seat' : 'The ${booking.heads} seats'} cost $paid.'
              : now.percent < 100
              ? 'comes back if you cancel today. That is ${now.percent}% of $paid.'
              : now.until == null
              ? 'comes back if you cancel now. That is $all, because '
                    '${organiserOf(ref, widget.trip)} has stopped selling seats. Once they are '
                    'back the usual steps count.'
              : 'comes back if you cancel by ${Format.day(now.until!)}. That is $all, because the '
                    'organiser changed the days.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 18),
        // One step is not a slope: nothing comes back from here on.
        if (steps.length > 1) ...[RefundSlope(steps, inSheet: true), const SizedBox(height: 18)],
        Text(
          [
            if (booking.heads == 1)
              'The seat is free again'
            else
              'This cancels it for ${booking.heads == 2 ? 'both' : 'all ${booking.heads}'} of '
                  '${booking.bookerGoes ? 'you' : 'them'}. The seats are free again',
            ' and the pass stops working. This cannot be undone.',
            if (booking.heads > 1)
              ' If only one cannot come, keep the trip and change who is coming on the pass.',
          ].join(),
          style: Type.body.ink(context),
        ),
        if (openIn(booking, ref.watch(expensesForProvider(booking.id))) case final open
            when open > 0) ...[
          const SizedBox(height: 10),
          Text(
            '${Format.inr(open)} is still open in your shared bills. They stay with the '
            'cancelled pass.',
            style: Type.body.ink(context),
          ),
        ],
        const SizedBox(height: 6),
        Text('Demo payment. No money moves.', style: Type.small.soft(context)),
        if (_refusal case final refusal?) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(refusal, style: Type.bodyStrong.copyWith(color: c.danger)),
          ),
        ],
        const SizedBox(height: 20),
        SlideToConfirm(
          label: 'Slide to cancel',
          doneLabel: 'Cancelled',
          onConfirmed: () => _cancel(now.amountInr),
        ),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Keep the trip',
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
