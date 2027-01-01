import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import 'batch_detail.dart';
import 'departures.dart';

/// What calling a batch off costs, name by name, and the slide that does it.
class CallOff extends ConsumerStatefulWidget {
  const CallOff(this.departure, {required this.leave, required this.onKeep, super.key});

  final Departure departure;
  final Leave leave;

  /// Thinks better of it.
  final VoidCallback onKeep;

  @override
  ConsumerState<CallOff> createState() => _CallOffState();
}

class _CallOffState extends ConsumerState<CallOff> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<bool> _callOff(int refund) async {
    final d = widget.departure;
    final reason = _reason.text;
    widget.leave((page) {
      final done = attemptDo(
        page,
        () => ref.read(batchesProvider.notifier).cancel(d.batch.id, reason: reason),
      );
      if (!done) return;
      showToast(
        page,
        refund == 0
            ? '${d.trek.name}, ${d.dates}, is called off.'
            : '${d.trek.name}, ${d.dates}, is called off. ${Format.inr(refund)} goes back.',
        icon: Icons.event_busy_outlined,
      );
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final d = widget.departure;
    final going = [
      for (final booking in ref.watch(batchBookingsProvider(d.batch.id)))
        if (!booking.isCancelled) booking,
    ];
    final refund = going.fold(0, (sum, booking) => sum + booking.fare.total);
    final outside = d.batch.offlineSeats;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Call off ${d.trek.name}, ${d.dates}?', style: Type.heading.ink(context)),
        const SizedBox(height: 10),
        if (going.isEmpty)
          Text('Nobody has paid in the app, so nothing goes back.', style: Type.body.soft(context))
        else ...[
          RollingNumber(
            refund,
            from: 0,
            prefix: '₹',
            style: Type.figure(34).ink(context),
            semanticsLabel: '${Format.inr(refund)} goes back',
          ),
          const SizedBox(height: 6),
          Text(
            'goes back to ${Format.plural(going.length, 'booking')}. When you call a batch off, '
            'everyone gets all of it, GST included.',
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 12),
          for (final booking in going)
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
        ],
        if (outside > 0) ...[
          const SizedBox(height: 10),
          Text(
            '${Format.plural(outside, 'seat was', 'seats were')} sold outside the app. '
            'Tell those people yourself.',
            style: Type.small.copyWith(color: c.warn),
          ),
        ],
        const SizedBox(height: 16),
        Entry(
          label: 'Reason',
          help: 'Everyone who booked will read it.',
          controller: _reason,
          lines: 2,
          formatters: [LengthLimitingTextInputFormatter(160)],
        ),
        const SizedBox(height: 16),
        // Larger letters would run under the thumb of the slider.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SlideToConfirm(
            label: 'Slide to call it off',
            doneLabel: 'Called off',
            onConfirmed: () => _callOff(refund),
          ),
        ),
        const SizedBox(height: 10),
        QuietButton(label: 'Keep the batch', expand: true, onPressed: widget.onKeep),
        const SizedBox(height: 12),
        Text(
          'No real money moves in this demo.',
          style: Type.small.soft(context),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
