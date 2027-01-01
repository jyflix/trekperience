import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/ui/charts.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/expenses.dart';
import '../../data/store/prepare.dart';
import 'cancel_trip.dart';
import 'moved_note.dart';
import 'pass_details.dart';
import 'refund_slope.dart';
import 'split_words.dart';
import 'trip_lookup.dart';

/// What is left to do for the next trip, each with how far it is.
class TripTodo extends ConsumerWidget {
  const TripTodo(this.trip, {super.key});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trip(:booking, :batch, :trek) = trip;
    final packed = ref.watch(packedProvider(trek.id));
    final permits = [for (final permit in trek.permits) permit.name];
    final sorted = ref.watch(permitsDoneProvider(trek.id));
    final ready = permits.where(sorted.contains).length;
    final shares = sharesBills(ref, booking);
    final bills = ref.watch(expensesForProvider(booking.id));
    final even = bills.isNotEmpty && openIn(booking, bills) == 0;
    final done = packed.done == packed.all && ready == permits.length && (even || bills.isEmpty);
    final today = ref.watch(todayProvider);
    final ahead = trip.daysToGo(today) > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MovedNote(trip, padding: const EdgeInsets.only(top: 22)),
        SectionTitle(
          !ahead
              ? 'With your group'
              : done
              ? 'Everything is ticked off'
              : 'Still to do',
        ),
        RowGroup(
          children: [
            if (ahead) ...[
              TrailRow(
                leading: _Progress(
                  Icons.backpack_outlined,
                  packed.all == 0 ? 1 : packed.done / packed.all,
                ),
                title: 'Packing',
                detail: packedWords(ref, trek.id),
                onTap: () => context.push(Routes.packing(trek.id)),
              ),
              if (permits.isNotEmpty)
                TrailRow(
                  leading: _Progress(Icons.badge_outlined, ready / permits.length),
                  title: permits.length == 1 ? permits.single : 'Permits',
                  detail: ready == permits.length
                      ? 'Sorted'
                      : permits.length == 1
                      ? 'See where to get it'
                      : '$ready of ${permits.length} sorted',
                  onTap: () => context.push(Routes.permits(trek.id)),
                ),
            ],
            // The button above leads to the trail by then.
            if (!ahead && booking.everyoneIn)
              TrailRow(
                leading: const _Progress(Icons.qr_code_2_rounded, null),
                title: 'Your pass',
                detail: '${booking.code}, checked in',
                onTap: () => context.push(Routes.pass(booking.id)),
              ),
            if (shares)
              TrailRow(
                leading: _Progress(Icons.call_split_rounded, even ? 1 : 0),
                title: 'Shared bills',
                detail: splitWords(ref, booking),
                onTap: () => context.push(Routes.split(booking.id)),
              ),
            TrailRow(
              leading: const _Progress(Icons.forum_outlined, null),
              title: 'Batch room',
              detail: roomWords(ref, batch.id),
              onTap: () => context.push(Routes.room(batch.id)),
            ),
          ],
        ),
        // Not something to do, so it stands apart.
        if (ahead && canCancel(trip))
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
            child: TrailRow(
              leading: const _Progress(Icons.event_busy_outlined, null),
              title: 'Cancel this trip',
              detail: _refundToday(today),
              onTap: () => showCancelTrip(context, trip),
            ),
          ),
      ],
    );
  }

  String _refundToday(DateTime today) {
    final now = refundSteps(
      start: trip.batch.start,
      today: today,
      totalInr: trip.booking.fare.total,
      freeUntil: trip.booking.moved?.freeUntil,
    ).first;
    return now.percent == 0
        ? 'Too close to the start for a refund'
        : now.percent == 100
        ? 'Until ${Format.day(now.until!)} all ${Format.inr(now.amountInr)} comes back'
        : 'Today ${Format.inr(now.amountInr)} would come back';
  }
}

/// An icon in a ring that closes as the thing gets done. Null for things that
/// are never done.
class _Progress extends StatelessWidget {
  const _Progress(this.icon, this.value);

  final IconData icon;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final value = this.value;
    if (value == null) {
      return SizedBox.square(dimension: 42, child: Icon(icon, size: 22, color: c.inkSoft));
    }
    final done = value >= 1;
    return ExcludeSemantics(
      child: RingGauge(
        value: value,
        size: 42,
        stroke: 4,
        color: done ? c.good : c.sun,
        child: Icon(done ? Icons.check_rounded : icon, size: 20, color: done ? c.good : c.inkSoft),
      ),
    );
  }
}
