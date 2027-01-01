import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access_panel.dart';
import 'dock_plan.dart';

/// The departures still to come, soonest first.
class DatesSection extends ConsumerStatefulWidget {
  const DatesSection({required this.trek, super.key});

  final Trek trek;

  @override
  ConsumerState<DatesSection> createState() => _DatesSectionState();
}

class _DatesSectionState extends ConsumerState<DatesSection> {
  bool _all = false;

  /// Enough to choose from without burying the rest of the page.
  static const _few = 4;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final batches = ref.watch(openBatchesForProvider(trek.id));
    final shown = _all || batches.length <= _few + 1 ? batches : batches.take(_few).toList();
    final month = ref.watch(todayProvider).month;
    final opens = {for (final batch in shown) batch.id: _opens(batch)};
    return Padding(
      padding: Space.pageOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Dates', padding: EdgeInsets.only(top: 38, bottom: 12)),
          if (batches.isEmpty)
            Text(_none(trek, month), style: Type.body.soft(context))
          else ...[
            RowGroup(
              children: [
                for (final batch in shown)
                  _DateRow(
                    batch: batch,
                    mine: _bookingOn(batch),
                    onTap: opens[batch.id],
                    // One full date must not push its price out of line.
                    hasArrows: opens.values.any((onTap) => onTap != null),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Price per person, before GST and extras.', style: Type.small.soft(context)),
            if (shown.length < batches.length)
              Align(
                alignment: Alignment.centerLeft,
                child: TextAction(
                  label: 'Show all ${batches.length} dates',
                  onTap: () => setState(() => _all = true),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _none(Trek trek, int month) => switch (trek.access) {
    Access.closed => 'Nothing is on sale while the trek is closed.',
    Access.restricted => 'Nothing is on sale while the trail is restricted.',
    _ => noDates(trek, month),
  };

  /// What the signed-in person has booked on [batch].
  /// Their own seat comes before one they have booked for somebody else.
  Booking? _bookingOn(Batch batch) {
    final booked = [
      for (final trip in ref.watch(myTripsProvider))
        if (trip.batch.id == batch.id && !trip.booking.isCancelled) trip.booking,
    ];
    return booked.where((booking) => booking.bookerGoes).firstOrNull ?? booked.firstOrNull;
  }

  /// Where a tap on [batch] leads for whoever is looking, if anywhere.
  VoidCallback? _opens(Batch batch) {
    final booking = _bookingOn(batch);
    if (booking != null) return () => context.push(Routes.pass(booking.id));
    if (ref.watch(currentUserProvider)?.id == batch.organiserId) {
      return () => context.push(Routes.editBatch(batch.id));
    }
    final mayBook =
        ref.watch(guardProvider).can(Permission.bookTreks) &&
        ref.watch(flagsProvider.select((flags) => flags.bookingOpen));
    if (!mayBook || ref.watch(seatsLeftProvider(batch.id)) == 0) return null;
    return () => context.push(Routes.book(batch.trekId, batchId: batch.id));
  }
}

class _DateRow extends ConsumerWidget {
  const _DateRow({
    required this.batch,
    required this.mine,
    required this.onTap,
    required this.hasArrows,
  });

  final Batch batch;

  /// What the signed-in person has booked on it.
  final Booking? mine;
  final VoidCallback? onTap;

  /// Whether the rows of this list have an arrow at their end.
  final bool hasArrows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final seats = ref.watch(seatsLeftProvider(batch.id));
    final full = seats == 0;
    final leader = batch.leaderId == null
        ? null
        : ref.watch(userByIdProvider(batch.leaderId!))?.name;
    // Date and leader give way to price and seats, and go above them when
    // there is no room beside.
    Widget pair(Widget left, Widget right) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [left, right],
    );
    return Pressable(
      onTap: onTap,
      depth: .015,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  pair(
                    Text(Format.range(batch.start, batch.end), style: Type.bodyStrong.ink(context)),
                    Text(
                      Format.inr(batch.priceInr),
                      style: Type.figure(19).tint(full ? c.inkSoft : c.ink),
                    ),
                  ),
                  const SizedBox(height: 3),
                  pair(
                    SnugText(
                      leader == null ? 'Leader to be named' : 'With $leader',
                      lines: null,
                      style: Type.small.soft(context),
                    ),
                    Text(
                      seatWords(seats),
                      style: seats <= _fewSeats
                          ? Type.smallStrong.tint(full ? c.inkSoft : c.warn)
                          : Type.small.soft(context),
                    ),
                  ),
                  if (mine case final mine?)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        mine.bookerGoes
                            ? 'You are on this one'
                            : 'Booked for ${Format.plural(mine.heads, 'other', 'others')}',
                        style: Type.smallStrong.tint(c.good),
                      ),
                    ),
                ],
              ),
            ),
            if (hasArrows)
              SizedBox(
                width: 26,
                child: onTap == null
                    ? null
                    : Align(
                        alignment: Alignment.centerRight,
                        child: Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 22),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

const _fewSeats = 5;

/// "Only 3 seats left", "12 seats left", "Full".
String seatWords(int seats) => switch (seats) {
  0 => 'Full',
  <= _fewSeats => 'Only ${Format.plural(seats, 'seat')} left',
  _ => '${Format.plural(seats, 'seat')} left',
};
