import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/confirm.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../domain/domain.dart';
import 'refund_slope.dart';
import 'trip_words.dart';

/// Whether its owner can still give this trip up.
bool canCancel(Trip trip) =>
    trip.booking.status == BookingStatus.confirmed && trip.batch.status == BatchStatus.open;

/// Shows exactly what comes back today and, after a slide, cancels. Returns the
/// refund, or null when the trip was kept.
Future<int?> showCancelTrip(BuildContext context, Trip trip) async {
  final refund = await showTrailSheet<int>(
    context,
    title: 'Cancel ${trip.trek.name}?',
    builder: (_) => _CancelSheet(trip),
  );
  if (refund != null && context.mounted) {
    showToast(
      context,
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

  Future<bool> _cancel() async {
    final int refund;
    try {
      refund = ref.read(bookingsProvider.notifier).cancel(widget.trip.booking.id);
    } on StoreRefusal catch (refusal) {
      setState(() => _refusal = refusal.message);
      return false;
    }
    // Long enough to see the slide finish.
    await Future<void>.delayed(Motion.settle);
    if (mounted) Navigator.of(context).pop(refund);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final Trip(:booking, :batch) = widget.trip;
    final c = context.palette;
    final steps = refundSteps(
      start: batch.start,
      today: ref.watch(todayProvider),
      totalInr: booking.fare.total,
    );
    final now = steps.first;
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
              ? 'comes back if you cancel today. You paid ${Format.inr(booking.fare.total)}.'
              : 'comes back if you cancel today. That is ${now.percent}% of '
                    '${Format.inr(booking.fare.total)}.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 18),
        // One step is not a slope: nothing comes back from here on.
        if (steps.length > 1) ...[RefundSlope(steps, inSheet: true), const SizedBox(height: 18)],
        Text(
          '${booking.heads == 1 ? 'Your seat goes' : 'Your ${booking.heads} seats go'} back on '
          'sale and the pass stops working. This cannot be undone.',
          style: Type.body.ink(context),
        ),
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
          label: 'Slide to cancel the trip',
          doneLabel: 'Cancelled',
          onConfirmed: _cancel,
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
