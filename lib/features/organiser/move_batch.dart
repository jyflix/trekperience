import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/confirm.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'who_has_seats.dart';

/// Asks before the days of a batch change that people have seats on. Returns
/// the reason they will read, which may be empty, or null when the days stay as
/// they are.
Future<String?> askToMove(BuildContext context, Departure d, {required Batch to}) =>
    showTrailSheet<String>(
      context,
      title: d.batch.start.isSameDay(to.start)
          ? 'Change ${d.trek.name} to ${Format.days(to.days)}?'
          : 'Move ${d.trek.name}?',
      builder: (_) => _MoveBatch(d, to: to),
    );

class _MoveBatch extends ConsumerStatefulWidget {
  const _MoveBatch(this.departure, {required this.to});

  final Departure departure;
  final Batch to;

  @override
  ConsumerState<_MoveBatch> createState() => _MoveBatchState();
}

class _MoveBatchState extends ConsumerState<_MoveBatch> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<bool> _move() async {
    // Long enough to see the slide finish.
    await Future<void>.delayed(Motion.settle);
    if (mounted) Navigator.of(context).pop(_reason.text.trim());
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.departure, to = widget.to;
    final going = standingOn(ref, d);
    final paid = going.fold(0, (sum, booking) => sum + booking.fare.total);
    final until = RefundPolicy.freeUntil(to.start, ref.watch(todayProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WasAndWillBe(d.batch, to),
        const SizedBox(height: 16),
        if (going.isEmpty)
          Text('Nobody has booked in the app.', style: Type.body.soft(context))
        else
          Text(
            '${Format.plural(d.heads, 'person has', 'people have')} planned around the old days. '
            'They hear of it at once. Whoever cannot come may cancel until ${Format.day(until)} '
            'and gets everything back, ${Format.inr(paid)}'
            '${going.length == 1 ? '' : ' if all of them do'}.',
            style: Type.body.soft(context),
          ),
        const SizedBox(height: 12),
        WhoHasSeats(d, bookings: going),
        if (going.isNotEmpty) ...[
          const SizedBox(height: 16),
          Entry(
            label: 'Reason',
            help: 'Everyone who booked will read it.',
            controller: _reason,
            lines: 2,
            formatters: [LengthLimitingTextInputFormatter(160)],
          ),
        ],
        const SizedBox(height: 20),
        SlideToConfirm(label: 'Slide to change the days', doneLabel: 'Changed', onConfirmed: _move),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Keep the old days',
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// The old days and the new ones, side by side.
class _WasAndWillBe extends StatelessWidget {
  const _WasAndWillBe(this.was, this.to);

  final Batch was, to;

  @override
  Widget build(BuildContext context) {
    Widget days(String word, Batch batch, TextStyle style) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(word, style: Type.small.soft(context)),
        const SizedBox(height: 2),
        Text(Format.range(batch.start, batch.end), style: style),
        Text(Format.days(batch.days), style: Type.small.soft(context)),
      ],
    );
    final figure = Type.figure(22, weight: 640);
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: days('Was', was, figure.soft(context))),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 0),
            child: Icon(Icons.arrow_forward_rounded, color: context.palette.inkSoft, size: 22),
          ),
          Expanded(child: days('Will be', to, figure.ink(context))),
        ],
      ),
    );
  }
}
