import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/fares.dart';
import '../../domain/domain.dart';

/// One line of a bill. [detail] says how it came about.
typedef FareLine = ({String label, String detail, int amountInr});

/// The bill for [heads] people, line by line. The lines always add up to the
/// fare the store charges.
List<FareLine> fareLines(Batch batch, {required int heads, required Extras extras}) {
  final fare = fareFor(batch, heads: heads, extras: extras);
  final days = batch.days;
  final people = Format.plural(heads, 'person', 'people');
  final span = Format.days(days);
  final off = Fare.groupDiscountPct(heads);
  return [
    (label: 'The trek', detail: '$people at ${Format.inr(batch.priceInr)}', amountInr: fare.base),
    if (extras.offloading)
      (
        label: 'Rucksack offloading',
        detail: '${Format.inr(Fare.offloadPerDayInr)} a day, $people, $span',
        amountInr: Fare.offloadPerDayInr * days * heads,
      ),
    if (extras.transport)
      (
        label: 'Shared transport',
        detail: '${Format.inr(Fare.transportInr)} there and back, $people',
        amountInr: Fare.transportInr * heads,
      ),
    for (final item in gearCatalog)
      if (extras.gearIds.contains(item.id) && item.rentPerDayInr != null)
        (
          label: gearShortName(item),
          detail: '${Format.inr(item.rentPerDayInr!)} a day, $people, $span',
          amountInr: item.rentPerDayInr! * days * heads,
        ),
    if (off > 0)
      (label: 'Group of $heads', detail: '$off% off the trek', amountInr: -fare.discount),
    (label: 'GST', detail: '${Fare.gstPct}% on all of it', amountInr: fare.gst),
  ];
}

/// What was paid for a booking, seats that were given up since in lines of
/// their own. They add up to [Booking.paidInr].
List<FareLine> receiptLines(Booking booking, Batch batch) => [
  ..._paidFor(booking, batch),
  for (final seat in booking.former)
    if (seat.fare case final fare?)
      (
        label: 'The seat of ${seat.person.name}',
        detail:
            'Given up on ${Format.day(seat.at)}. '
            '${seat.refundInr == 0 ? 'Nothing' : Format.inr(seat.refundInr)} came back.',
        amountInr: fare.total,
      ),
];

/// Prices may have changed since, so it only goes into detail when today's
/// still lead to the same bill.
List<FareLine> _paidFor(Booking booking, Batch batch) {
  final fare = booking.fare;
  if (fareFor(batch, heads: booking.heads, extras: booking.extras) == fare) {
    return fareLines(batch, heads: booking.heads, extras: booking.extras);
  }
  final people = Format.plural(booking.heads, 'person', 'people');
  return [
    (label: 'The trek', detail: people, amountInr: fare.base),
    if (fare.extras > 0) (label: 'Extras', detail: people, amountInr: fare.extras),
    if (fare.discount > 0) (label: 'Group discount', detail: '', amountInr: -fare.discount),
    (label: 'GST', detail: '${Fare.gstPct}%', amountInr: fare.gst),
  ];
}

/// "Rucksack" for "Rucksack, 50 litres, with rain cover".
String gearShortName(GearItem item) => item.name.split(RegExp(', | with ')).first;

/// The lines of a bill under one another, amounts in one column.
class FareList extends StatelessWidget {
  const FareList(this.lines, {this.total, super.key});

  final List<FareLine> lines;

  /// Adds a closing line.
  final int? total;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(line.label, style: Type.label.ink(context)),
                        if (line.detail.isNotEmpty)
                          Text(line.detail, style: Type.small.soft(context)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    line.amountInr < 0
                        ? '− ${Format.inr(-line.amountInr)}'
                        : Format.inr(line.amountInr),
                    style: Type.figure(
                      17,
                      width: 84,
                    ).copyWith(color: line.amountInr < 0 ? c.good : c.ink, height: 1.2),
                  ),
                ],
              ),
            ),
          ),
        if (total case final total?) ...[
          const SizedBox(height: 8),
          Divider(height: 1, thickness: 1, color: c.line),
          const SizedBox(height: 12),
          MergeSemantics(
            child: Row(
              children: [
                Expanded(child: Text('Total', style: Type.heading.ink(context))),
                Text(Format.inr(total), style: Type.figure(26, weight: 700).ink(context)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
