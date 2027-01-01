import '../../domain/domain.dart';
import '../catalog/gear_data.dart';
import '../fares.dart';
import 'batches.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';

/// Who is going where. Newest booking first.
List<Booking> seedBookings(
  Moments when,
  SeedBatches batches,
  List<Trek> treks,
  List<AppUser> users,
) {
  final desk = _Desk(when, {for (final user in users) user.id: user});
  _fillOnTrail(desk, batches.onTrail);
  _fillNext(desk, batches.next);
  _bookAnanya(desk, batches, {for (final trek in treks) trek.id: trek});
  for (final batch in batches.past) {
    final isMeeras = batch.organiserId == DemoAccounts.organiser;
    desk.fill(batch, isMeeras ? 3 : 2);
  }
  for (final batch in batches.ahead) {
    final daysAway = when.today.daysUntil(batch.start);
    if (daysAway <= 75) desk.fill(batch, daysAway <= 30 ? 2 : 1);
  }
  return desk.made..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

/// Eleven people. Seven have been ticked off; the rest came up with the second
/// vehicle and are waiting for Stanzin to find them.
void _fillOnTrail(_Desk desk, Batch batch) {
  desk
    ..book(
      batch,
      Cast.vikram,
      friends: const [('Lakshmi Iyer', 34), ('Karthik Raman', 37)],
      daysAgo: 31,
      checkedIn: 3,
    )
    ..book(batch, Cast.harpreet, daysAgo: 24, checkedIn: 1)
    ..book(
      batch,
      Cast.debjani,
      friends: const [('Sourav Mukherjee', 45)],
      daysAgo: 22,
      checkedIn: 2,
      extras: const Extras(offloading: true),
    )
    ..book(
      batch,
      Cast.aditya,
      friends: const [('Ipsita Mohanty', 29), ('Sushant Das', 31)],
      daysAgo: 17,
      checkedIn: 1,
      extras: const Extras(transport: true),
    )
    ..book(
      batch,
      Cast.kavya,
      friends: const [('Bhavana Reddy', 24)],
      daysAgo: 9,
      extras: const Extras(transport: true),
    );
}

void _fillNext(_Desk desk, Batch batch) {
  final rentable = [
    for (final item in gearCatalog)
      if (item.rentPerDayInr != null) item.id,
  ];
  desk
    ..book(
      batch,
      DemoAccounts.member,
      friends: const [('Tejas Deshmukh', 25)],
      daysAgo: 16,
      extras: Extras(transport: true, gearIds: rentable.take(2).toSet()),
    )
    ..book(batch, Cast.imran, daysAgo: 12)
    ..book(batch, Cast.sneha, friends: const [('Manasi Patil', 27)], daysAgo: 8)
    ..book(batch, Cast.rahul, daysAgo: 3);
}

/// The rest of Ananya's year: up to two treks done with a batch, one further
/// ahead, and one she called off. Somewhere new each time, and nothing too hard.
void _bookAnanya(_Desk desk, SeedBatches batches, Map<String, Trek> treks) {
  const her = DemoAccounts.member;
  final been = {batches.next.trekId};
  bool suits(Batch batch) =>
      !been.contains(batch.trekId) &&
      treks[batch.trekId]!.difficulty.index <= Difficulty.moderate.index &&
      desk.isFree(her, batch);

  for (final batch in batches.past) {
    if (been.length == 3) break;
    if (!suits(batch)) continue;
    desk.book(
      batch,
      her,
      friends: been.length == 1 ? const [('Tejas Deshmukh', 25)] : const [],
      daysAgo: desk.daysSince(batch.start) + 26,
    );
    been.add(batch.trekId);
  }

  for (final (daysAhead, bookedAgo, cancelledAgo) in const [(30, 5, null), (18, 11, 2)]) {
    for (final batch in batches.ahead) {
      if (-desk.daysSince(batch.start) < daysAhead || !suits(batch) || !desk.hasRoom(batch, 1)) {
        continue;
      }
      desk.book(batch, her, daysAgo: bookedAgo, cancelledDaysAgo: cancelledAgo);
      been.add(batch.trekId);
      break;
    }
  }
}

class _Desk {
  _Desk(this._when, this._users)
    : _members = [
        for (final user in _users.values)
          if (user.role == Role.member && !user.suspended && user.id != DemoAccounts.member)
            user.id,
      ];

  final Moments _when;
  final Map<String, AppUser> _users;
  final List<String> _members;
  final _dice = Dice('bookings');
  final _batchOf = <String, Batch>{};
  final made = <Booking>[];

  /// Negative for dates still to come.
  int daysSince(DateTime date) => date.daysUntil(_when.today);

  bool hasRoom(Batch batch, int heads) {
    var left = batch.capacity - batch.offlineSeats;
    for (final booking in made) {
      if (booking.batchId == batch.id && !booking.isCancelled) {
        left -= booking.heads;
      }
    }
    return left >= heads;
  }

  bool isFree(String userId, Batch batch) => !made.any(
    (booking) =>
        booking.userId == userId && !booking.isCancelled && _batchOf[booking.id]!.overlaps(batch),
  );

  /// Books up to [count] groups of members who have nothing else on, leaving a
  /// seat for whoever is holding the phone.
  void fill(Batch batch, int count) {
    for (var i = 0; i < count; i++) {
      final free = [
        for (final id in _members)
          if (isFree(id, batch)) id,
      ];
      final friends = _dice.pick(const [0, 0, 0, 1, 1, 2, 3]);
      if (free.isEmpty || !hasRoom(batch, friends + 2)) continue;
      final daysAhead = _dice.between(12, 44);
      final daysAgo = daysSince(batch.start) + daysAhead;
      book(
        batch,
        _dice.pick(free),
        friends: [for (final name in _dice.some(_friends, friends)) (name, _dice.between(19, 56))],
        // Bookings for dates still far off were made in the last few weeks.
        daysAgo: daysAgo > 0 ? daysAgo : _dice.between(1, 24),
        extras: Extras(offloading: _dice.chance(.2), transport: _dice.chance(.5)),
        cancelledDaysAgo: batch.isOver && _dice.chance(.1)
            ? daysSince(batch.start) + _dice.between(2, 11)
            : null,
      );
    }
  }

  void book(
    Batch batch,
    String userId, {
    List<(String, int)> friends = const [],
    Extras extras = const Extras(),
    required int daysAgo,
    int checkedIn = 0,
    int? cancelledDaysAgo,
  }) {
    final user = _users[userId]!;
    final id = 'bk-${made.length + 1}';
    final people = [
      Participant(
        id: '$id-1',
        name: user.name,
        age: DemoAccounts.ages[userId] ?? Dice('age $userId').between(23, 52),
        phone: user.phone,
        bloodGroup: user.bloodGroup,
        isSelf: true,
      ),
      for (final (index, (name, age)) in friends.indexed)
        Participant(
          id: '$id-${index + 2}',
          name: name,
          age: age,
          phone: user.phone,
          bloodGroup: _dice.pick(const ['A+', 'B+', 'O+', 'AB+']),
        ),
    ];
    final present = batch.status == BatchStatus.completed ? people.length : checkedIn;
    final booking = Booking(
      id: id,
      code: _freshCode(),
      userId: userId,
      trekId: batch.trekId,
      batchId: batch.id,
      people: people,
      extras: extras,
      fare: fareFor(batch, heads: people.length, extras: extras),
      status: switch (batch.status) {
        BatchStatus.completed => BookingStatus.completed,
        _ when present == people.length => BookingStatus.checkedIn,
        _ => BookingStatus.confirmed,
      },
      paidWith: _dice.pick(const ['UPI', 'UPI', 'UPI', 'Card', 'Net banking']),
      createdAt: _when.at(daysAgo, _dice.between(9, 22), _dice.between(0, 59)),
      checkedInIds: {for (final person in people.take(present)) person.id},
    );
    _batchOf[id] = batch;
    made.add(
      cancelledDaysAgo == null
          ? booking
          : _cancel(booking, batch, _when.at(cancelledDaysAgo, 20, 15)),
    );
  }

  static Booking _cancel(Booking booking, Batch batch, DateTime at) => booking.copyWith(
    status: BookingStatus.cancelled,
    checkedInIds: const {},
    cancelledAt: at,
    refundInr: RefundPolicy.refundFor(booking.fare.total, batch.start, at),
  );

  String _freshCode() {
    while (true) {
      final code = _dice.bookingCode();
      if (made.every((booking) => booking.code != code)) return code;
    }
  }
}

const _friends = [
  'Aarav Shetty',
  'Abhishek Tiwari',
  'Alisha Fernandes',
  'Amruta Joshi',
  'Ankit Saini',
  'Bhavna Solanki',
  'Chetan Gowda',
  'Deepa Nair',
  'Devika Pillai',
  'Farhan Siddiqui',
  'Gauri Sawant',
  'Girish Kamath',
  'Hema Subramanian',
  'Himanshu Bisht',
  'Ira Banerjee',
  'Jaspreet Kaur',
  'Kartik Solanki',
  'Keshav Pradhan',
  'Lobsang Tamang',
  'Madhuri Kale',
  'Mohit Chawla',
  'Nandini Rao',
  'Neha Dutta',
  'Parth Trivedi',
  'Pooja Baruah',
  'Pranav Menon',
  'Rashmi Hegde',
  'Ruchi Agnihotri',
  'Saad Khan',
  'Sameer Deshpande',
  'Shalini Murthy',
  'Shreya Ghosh',
  'Sudha Ranganathan',
  'Tanvi Kulkarni',
  'Tenzin Choden',
  'Uday Chavan',
  'Varun Malhotra',
  'Vidya Bhat',
];
