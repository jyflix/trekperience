import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/outside.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/expenses.dart';
import '../../data/store/guard.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'bill_sheets.dart';
import 'grow.dart';
import 'level_rope.dart';
import 'split_words.dart';
import 'trip_lookup.dart';
import 'trip_words.dart';

/// What the people on one booking have paid for each other, and the fewest
/// payments that bring them level again.
class SplitScreen extends ConsumerWidget {
  const SplitScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripByIdProvider(bookingId));
    final me = ref.watch(currentUserProvider);
    if (trip == null || trip.booking.userId != me?.id) return _NoBills(trip: trip);
    if (trip.booking.heads < 2) return _Alone(trip);

    final booking = trip.booking;
    final bills = ref.watch(expensesForProvider(bookingId));
    final mayEdit = ref.watch(guardProvider).can(Permission.splitExpenses);
    final names = Nicknames(booking.people);
    final people = {for (final person in booking.people) person.name}.toList();
    final owed = balances(bills, people);
    final open = settle(bills, people);
    final last = bills.where((bill) => bill.isPayback).firstOrNull;

    return TrailPage(
      title: 'Shared bills',
      lede: '${trip.trek.name}, ${trip.batch.dates}',
      actions: [
        if (bills.isNotEmpty)
          RoundAction(
            icon: Icons.ios_share_rounded,
            label: 'Share the bills as text',
            onPressed: () => Outside.share(
              context,
              splitMessage(trip, bills),
              subject: 'Shared bills, ${trip.trek.name}',
            ),
          ),
      ],
      bottom: mayEdit
          ? SunButton(
              label: 'Add a bill',
              icon: Icons.add_rounded,
              onPressed: () => showAddBill(context, booking),
            )
          : null,
      children: [
        LevelRope(
          scene: trip.trek.scene,
          mates: [for (final name in people) (name: names.start(name), amountInr: owed[name] ?? 0)],
          payment: last == null
              ? null
              : (
                  id: last.id,
                  from: people.indexOf(last.paidBy),
                  to: people.indexOf(last.among.single),
                ),
        ),
        if (bills.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 22, 4, 0),
            child: Text(
              'Nobody owes anything yet. Add what someone pays for the others, and the app '
              'works out who gives whom how much.',
              style: Type.body.ink(context),
            ),
          )
        else ...[
          Grow(
            child: _ToGetEven(open: open, names: names, booking: booking, mayEdit: mayEdit),
          ),
          SectionTitle('${Format.inr(totalOf(bills))} spent together'),
          RowGroup(
            children: [
              for (final bill in bills)
                _BillRow(
                  key: ValueKey(bill.id),
                  bill: bill,
                  names: names,
                  everyone: people.length,
                  onTap: () => showBill(context, booking, bill, mayEdit: mayEdit),
                ),
            ],
          ),
        ],
        if (!mayEdit)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text(
              'Your account is paused, so you can read the bills but not change them.',
              style: Type.small.soft(context),
            ),
          ),
      ],
    );
  }
}

/// The payments that are left, each with the button that ends it.
class _ToGetEven extends ConsumerWidget {
  const _ToGetEven({
    required this.open,
    required this.names,
    required this.booking,
    required this.mayEdit,
  });

  final List<Settlement> open;
  final Nicknames names;
  final Booking booking;
  final bool mayEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    if (open.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 0),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: c.good, size: 24),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                'Everyone is even. Nobody owes anybody.',
                style: Type.bodyStrong.ink(context),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          open.length == 1 ? 'One payment makes it even' : '${open.length} payments make it even',
        ),
        for (final (i, payment) in open.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Ascend(
              key: ValueKey((payment.from, payment.to)),
              order: i,
              child: _PaymentLine(
                payment: payment,
                names: names,
                onPaid: mayEdit
                    ? () => attemptDo(
                        context,
                        () => ref
                            .read(expensesProvider.notifier)
                            .add(
                              groupId: booking.id,
                              title: paidBack,
                              amountInr: payment.amountInr,
                              paidBy: payment.from,
                              among: [payment.to],
                            ),
                      )
                    : null,
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          'Pay each other by UPI or in cash. No money moves in the app, it only keeps count.',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}

class _PaymentLine extends StatelessWidget {
  const _PaymentLine({required this.payment, required this.names, required this.onPaid});

  final Settlement payment;
  final Nicknames names;
  final VoidCallback? onPaid;

  @override
  Widget build(BuildContext context) {
    final from = names.start(payment.from), to = names.inside(payment.to);
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$from ${payment.from == names.you ? 'pay' : 'pays'} $to',
                  style: Type.body.ink(context),
                ),
                Text(
                  Format.inr(payment.amountInr),
                  style: Type.figure(
                    27,
                    weight: 700,
                  ).copyWith(color: context.palette.ink, height: 1.15),
                ),
              ],
            ),
          ),
          if (onPaid != null)
            QuietButton(label: 'Mark as paid', icon: Icons.check_rounded, onPressed: onPaid),
        ],
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.bill,
    required this.names,
    required this.everyone,
    required this.onTap,
    super.key,
  });

  final Expense bill;
  final Nicknames names;
  final int everyone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final payer = names.start(bill.paidBy);
    final back = bill.isPayback;
    return TrailRow(
      title: back ? '$payer paid ${names.inside(bill.among.single)} back' : bill.title,
      detail: back
          ? Format.day(bill.at)
          : '$payer paid ${amongWords(bill, names, everyone)}, ${Format.day(bill.at)}',
      trailing: Text(
        Format.inr(bill.amountInr),
        style: Type.figure(19, width: 84).copyWith(color: back ? c.good : c.ink),
      ),
      onTap: onTap,
    );
  }
}

/// A booking for one has nobody to split with.
class _Alone extends StatelessWidget {
  const _Alone(this.trip);

  final Trip trip;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Shared bills',
    children: [
      EmptyState(
        scene: trip.trek.scene,
        title: 'Nobody to split with',
        message:
            'Bills are shared between the people on one booking. On this one it is only '
            '${trip.booking.people.first.isSelf ? 'you' : firstName(trip.booking.leadName)}.',
        action: 'Open the pass',
        onAction: () => context.push(Routes.pass(trip.booking.id)),
      ),
    ],
  );
}

class _NoBills extends StatelessWidget {
  const _NoBills({required this.trip});

  /// Null when there is no such booking.
  final Trip? trip;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Shared bills',
    children: [
      EmptyState(
        scene: trip?.trek.scene ?? EmptyState.quiet,
        title: trip == null ? 'There are no bills here' : 'These bills are not yours',
        message: trip == null
            ? 'The booking is not on this phone. Shared bills are kept with each of your trips.'
            : 'Only the person who booked can see what the group has spent.',
        action: 'My trips',
        onAction: () => context.push(Routes.trips),
      ),
    ],
  );
}
