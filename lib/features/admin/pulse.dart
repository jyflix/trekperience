/// The few numbers the overview shows, and which way they are going.
///
/// The functions are pure: give them any batches, bookings and people.
library;

import '../../core/map/india_map.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// A number now, and the same number a week earlier.
typedef Trend = ({int now, int before});

extension TrendWords on Trend {
  int get change => now - before;

  /// "3 more than a week ago". Says it in words, so that the direction never
  /// rests on an arrow or a colour.
  String get words => switch (change) {
    0 => 'same as the week before',
    > 0 => '${Format.count(change)} more than the week before',
    _ => '${Format.count(-change)} fewer than the week before',
  };
}

/// People walking today, and on this day a week ago.
Trend onTheTrail(Iterable<Batch> batches, Iterable<Booking> bookings, DateTime now) {
  final sold = _seats(bookings);
  int walking(DateTime day) => batches
      .where((batch) => batch.status != BatchStatus.cancelled && batch.dayNumberOn(day) != null)
      .fold(0, (sum, batch) => sum + batch.offlineSeats + (sold[batch.id] ?? 0));
  return (now: walking(now), before: walking(now.plusDays(-7)));
}

/// Bookings made in the last seven days, and in the seven before those.
Trend bookedLately(Iterable<Booking> bookings, DateTime now) =>
    _lately(bookings.map((booking) => booking.createdAt), now);

/// Accounts opened in the last seven days, and in the seven before those.
Trend joinedLately(Iterable<AppUser> people, DateTime now) =>
    _lately(people.map((person) => person.joined), now);

Trend _lately(Iterable<DateTime> moments, DateTime now) {
  var recent = 0, earlier = 0;
  for (final at in moments) {
    final days = at.daysUntil(now);
    if (days >= 0 && days < 7) recent++;
    if (days >= 7 && days < 14) earlier++;
  }
  return (now: recent, before: earlier);
}

Map<String, int> _seats(Iterable<Booking> bookings) {
  final seats = <String, int>{};
  for (final booking in bookings) {
    if (booking.isCancelled) continue;
    seats[booking.batchId] = (seats[booking.batchId] ?? 0) + booking.heads;
  }
  return seats;
}

/// Where India is going: people with a seat on a batch that is out or still to
/// come, by the map's state codes. [names] has the states behind each code,
/// because Ladakh shares a shape with Jammu and Kashmir.
typedef StateSeats = ({Map<String, int> seats, Map<String, Set<String>> names});

StateSeats seatsByState(Iterable<Batch> batches, Iterable<Booking> bookings, Iterable<Trek> treks) {
  final sold = _seats(bookings);
  final states = {for (final trek in treks) trek.id: trek.state};
  final seats = <String, int>{};
  final names = <String, Set<String>>{};
  for (final batch in batches) {
    final state = states[batch.trekId];
    final code = state == null ? null : IndiaGeometry.codeOf(state);
    final people = sold[batch.id] ?? 0;
    if (code == null || batch.isOver || people == 0) continue;
    seats[code] = (seats[code] ?? 0) + people;
    (names[code] ??= {}).add(state!);
  }
  return (seats: seats, names: names);
}
