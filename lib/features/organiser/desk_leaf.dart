import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/outside.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/confirm.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/seed/people.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';
import 'batch_sheet.dart';
import 'desk_filter.dart';

/// The lower half of a ticket: who comes, what they asked for, what they paid,
/// and what the desk can do about it.
class DeskLeaf extends ConsumerStatefulWidget {
  const DeskLeaf({required this.entry, required this.now, super.key});

  final DeskEntry entry;
  final DateTime now;

  @override
  ConsumerState<DeskLeaf> createState() => _DeskLeafState();
}

class _DeskLeafState extends ConsumerState<DeskLeaf> {
  bool _cancelling = false;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Booking get _booking => widget.entry.booking;

  Future<bool> _cancel() async {
    final name = _booking.leadName;
    final back = attempt(
      context,
      () => ref.read(bookingsProvider.notifier).cancel(_booking.id, reason: _reason.text),
    );
    if (back == null) return false;
    showToast(
      context,
      '$name gets ${Format.inr(back)} back. The ${_booking.heads == 1 ? 'seat is' : 'seats are'} '
      'free again.',
      icon: Icons.check_rounded,
    );
    if (mounted) setState(() => _cancelling = false);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry, booking = _booking;
    final d = entry.departure;
    final canCancel = booking.status == BookingStatus.confirmed && d.isAhead;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SelectableText(booking.code, style: Type.figure(22).ink(context)),
              Text(
                'Booked ${Format.ago(booking.createdAt, widget.now)}',
                style: Type.small.soft(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final person in booking.people)
            _Line(
              '${person.name}, ${person.age}',
              trailing: booking.checkedInIds.contains(person.id)
                  ? Icon(
                      Icons.how_to_reg_rounded,
                      size: 20,
                      color: context.palette.good,
                      semanticLabel: 'Checked in',
                    )
                  : null,
              strong: true,
            ),
          ..._extras(context),
          const _Gap(),
          ..._money(context),
          if (_phone case final phone?) ...[
            const _Gap(),
            _Contact(name: booking.leadName, phone: phone),
          ],
          const SizedBox(height: 14),
          if (_cancelling)
            Ascend(child: _confirm(context))
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                QuietButton(
                  label: 'See the batch',
                  icon: Icons.calendar_month_outlined,
                  onPressed: () => showBatch(context, d.batch.id),
                ),
                if (!booking.isCancelled && !d.batch.isOver)
                  QuietButton(
                    label: 'Batch room',
                    icon: Icons.forum_outlined,
                    onPressed: () => context.push(Routes.room(d.batch.id)),
                  ),
                if (canCancel)
                  QuietButton(
                    label: 'Cancel it',
                    icon: Icons.close_rounded,
                    danger: true,
                    onPressed: () => setState(() => _cancelling = true),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String? get _phone {
    final own = widget.entry.booker?.phone ?? '';
    if (own.isNotEmpty) return own;
    for (final person in _booking.people) {
      if (person.phone.isNotEmpty) return person.phone;
    }
    return null;
  }

  List<Widget> _extras(BuildContext context) {
    final extras = _booking.extras, heads = _booking.heads;
    if (extras.isEmpty) return const [];
    return [
      const _Gap(),
      if (extras.offloading)
        _Line('${Format.plural(heads, 'rucksack')} to carry', icon: Icons.backpack_outlined),
      if (extras.transport)
        _Line(
          '${Format.plural(heads, 'seat')} in the vehicle',
          icon: Icons.directions_car_outlined,
        ),
      for (final item in gearCatalog)
        if (extras.gearIds.contains(item.id))
          _Line('$heads × ${item.name}', icon: Icons.sell_outlined),
    ];
  }

  List<Widget> _money(BuildContext context) {
    final fare = _booking.fare;
    final back = _booking.refundInr;
    return [
      _Line('${Format.plural(_booking.heads, 'seat')} on the trek', amount: fare.base),
      if (fare.extras > 0) _Line('Extras', amount: fare.extras),
      if (fare.discount > 0) _Line('Group discount', amount: -fare.discount),
      _Line('GST, ${Fare.gstPct}%', amount: fare.gst),
      _Line('Paid by ${_booking.paidWith}', amount: fare.total, strong: true),
      if (_booking.isCancelled && back != null)
        _Line(
          _booking.cancelledAt == null
              ? 'Went back'
              : 'Went back on ${Format.day(_booking.cancelledAt!)}',
          amount: back,
        ),
      for (final seat in _booking.former)
        if (seat.fare case final fare?)
          _Line(
            '${seat.person.name} gave up a seat of ${Format.inr(fare.total)} on '
            '${Format.day(seat.at)}. Went back',
            amount: seat.refundInr,
          )
        else
          _Line('${seat.takenBy} took the seat of ${seat.person.name} on ${Format.day(seat.at)}'),
    ];
  }

  Widget _confirm(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Cancel for ${_booking.leadName}?', style: Type.heading.ink(context)),
      const SizedBox(height: 6),
      Text(
        'When you cancel, all ${Format.inr(_booking.fare.total)} goes back, GST included. '
        '${_booking.heads == 1 ? 'The seat is' : 'The ${_booking.heads} seats are'} for sale again.',
        style: Type.small.soft(context),
      ),
      const SizedBox(height: 14),
      Entry(
        label: 'Reason',
        help: '${_booking.leadName.split(' ').first} will read it.',
        controller: _reason,
        lines: 2,
        formatters: [LengthLimitingTextInputFormatter(160)],
      ),
      const SizedBox(height: 14),
      SlideToConfirm(label: 'Slide to cancel', doneLabel: 'Cancelled', onConfirmed: _cancel),
      const SizedBox(height: 10),
      QuietButton(
        label: 'Keep the booking',
        expand: true,
        onPressed: () => setState(() => _cancelling = false),
      ),
      const SizedBox(height: 10),
      Text(
        'No real money moves in this demo.',
        style: Type.small.soft(context),
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 25, thickness: 1, color: context.palette.line);
}

class _Line extends StatelessWidget {
  const _Line(this.label, {this.amount, this.icon, this.trailing, this.strong = false});

  final String label;
  final int? amount;
  final IconData? icon;
  final Widget? trailing;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 19, color: context.palette.inkSoft),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            label,
            style: strong ? Type.smallStrong.ink(context) : Type.small.soft(context),
          ),
        ),
        ?trailing,
        if (amount case final amount?) ...[
          const SizedBox(width: 12),
          Text(
            amount < 0 ? '−${Format.inr(-amount)}' : Format.inr(amount),
            style: strong
                ? Type.figure(18).ink(context)
                : Type.figure(15, weight: 560).soft(context),
          ),
        ],
      ],
    ),
  );
}

/// The number, and what is true about it: nobody in the demo can be rung.
class _Contact extends StatelessWidget {
  const _Contact({required this.name, required this.phone});

  final String name, phone;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(phone, style: Type.smallStrong.ink(context)),
            Text(isSampleNumber(phone) ? sampleNumberNote : name, style: Type.small.soft(context)),
          ],
        ),
      ),
      const SizedBox(width: 12),
      RoundAction(
        icon: Icons.call_outlined,
        label: 'Call $name',
        onPressed: () => Outside.call(context, phone),
      ),
    ],
  );
}
