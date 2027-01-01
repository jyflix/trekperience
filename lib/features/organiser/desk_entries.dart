import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/store/revenue.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'desk_filter.dart';

/// Every booking on the signed-in organiser's batches, newest first.
final deskEntriesProvider = Provider<List<DeskEntry>>((ref) {
  final departures = {for (final d in ref.watch(departuresProvider)) d.batch.id: d};
  return [
    for (final booking in ref.watch(booksProvider).bookings)
      if (departures[booking.batchId] case final departure?)
        DeskEntry(
          booking: booking,
          departure: departure,
          booker: ref.watch(userByIdProvider(booking.userId)),
        ),
  ]..sort((a, b) => b.booking.createdAt.compareTo(a.booking.createdAt));
});

/// What has to stand ready on the first morning of a batch.
@immutable
class Prep {
  const Prep({
    required this.people,
    required this.rucksacks,
    required this.rides,
    required this.gear,
  });

  /// Adds up what people ticked when they booked. Extras count for everybody
  /// on a booking.
  factory Prep.of(Iterable<Booking> bookings) {
    var people = 0, rucksacks = 0, rides = 0;
    final gear = <String, int>{};
    for (final booking in bookings) {
      if (booking.isCancelled) continue;
      people += booking.heads;
      if (booking.extras.offloading) rucksacks += booking.heads;
      if (booking.extras.transport) rides += booking.heads;
      for (final id in booking.extras.gearIds) {
        gear[id] = (gear[id] ?? 0) + booking.heads;
      }
    }
    return Prep(
      people: people,
      rucksacks: rucksacks,
      rides: rides,
      // In the order of the catalogue, which is the order of the shelves.
      gear: [
        for (final item in gearCatalog)
          if (gear[item.id] case final count?) (item: item, count: count),
      ],
    );
  }

  final int people;

  /// For a mule or a porter.
  final int rucksacks;

  /// Seats in the shared vehicle.
  final int rides;
  final List<({GearItem item, int count})> gear;

  int get pieces => gear.fold(0, (sum, line) => sum + line.count);

  bool get isNothing => rucksacks == 0 && rides == 0 && gear.isEmpty;

  /// "2 rucksacks to carry, 4 seats in the vehicle, 3 things to rent out"
  String get inWords => [
    if (rucksacks > 0) '${Format.plural(rucksacks, 'rucksack')} to carry',
    if (rides > 0) '${Format.plural(rides, 'seat')} in the vehicle',
    if (pieces > 0) '${Format.plural(pieces, 'thing')} to rent out',
  ].join(', ');
}

/// A heading for bookings of about the same age.
String bookedWhen(DateTime at, DateTime now) {
  final days = at.daysUntil(now);
  if (days < 1) return 'Today';
  if (days < 7) return 'Last 7 days';
  return at.year == now.year ? Format.month(at.month) : '${Format.month(at.month)} ${at.year}';
}
