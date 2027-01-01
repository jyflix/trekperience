import '../dates.dart';
import '../json.dart';
import 'app_user.dart';
import 'fare.dart';

/// An adult, as far as booking goes.
const adultAge = 18;

class Participant {
  const Participant({
    this.id = '',
    required this.name,
    required this.age,
    this.phone = '',
    this.bloodGroup,
    this.healthNote = '',
    this.emergency,
    this.isSelf = false,
  });

  /// Given by the store when the booking is made.
  final String id;
  final String name;
  final int age;
  final String phone;
  final String? bloodGroup;

  /// What the leader should know about them, and whom to ring. Only for people
  /// somebody else booked for: the booker's own are in their profile. Shown
  /// where those are shown, and nowhere else.
  final String healthNote;
  final EmergencyContact? emergency;

  /// Whether this is the person who made the booking.
  final bool isSelf;

  Participant copyWith({
    String? id,
    String? name,
    int? age,
    String? phone,
    String? bloodGroup,
    bool? isSelf,
  }) => Participant(
    id: id ?? this.id,
    name: name ?? this.name,
    age: age ?? this.age,
    phone: phone ?? this.phone,
    bloodGroup: bloodGroup ?? this.bloodGroup,
    healthNote: healthNote,
    emergency: emergency,
    isSelf: isSelf ?? this.isSelf,
  );

  /// Nothing but who it was, for when they are not coming any more.
  Participant get nameOnly => Participant(id: id, name: name, age: age, isSelf: isSelf);

  /// Whether [other] has the same name and age, and so may be the same person.
  bool isNamesakeOf(Participant other) =>
      age == other.age && name.trim().toLowerCase() == other.name.trim().toLowerCase();

  Json toJson() => {
    'id': id,
    'name': name,
    'age': age,
    'phone': phone,
    'bloodGroup': bloodGroup,
    'healthNote': healthNote,
    'emergency': emergency?.toJson(),
    'isSelf': isSelf,
  };

  factory Participant.fromJson(Json j) => Participant(
    id: j.text('id'),
    name: j.text('name'),
    age: j.whole('age'),
    phone: j.text('phone'),
    bloodGroup: j.textOrNull('bloodGroup'),
    healthNote: j.text('healthNote'),
    emergency: switch (j.object('emergency')) {
      null => null,
      final contact => EmergencyContact.fromJson(contact),
    },
    isSelf: j.flag('isSelf'),
  );
}

/// Somebody who had a seat on a booking and is not coming any more, and what
/// became of their seat.
class FormerSeat {
  const FormerSeat({
    required this.person,
    required this.at,
    this.fare,
    this.refundInr = 0,
    this.takenBy = '',
  });

  final Participant person;
  final DateTime at;

  /// What the seat had cost. Null when somebody else took it: then no money
  /// went anywhere.
  final Fare? fare;
  final int refundInr;

  /// The name of whoever goes instead. Empty when the seat was given up.
  final String takenBy;

  bool get wasGivenUp => fare != null;

  Json toJson() => {
    'person': person.toJson(),
    'at': writeInstant(at),
    'fare': fare?.toJson(),
    'refundInr': refundInr,
    'takenBy': takenBy,
  };

  factory FormerSeat.fromJson(Json j) => FormerSeat(
    person: Participant.fromJson(j.object('person') ?? const {}),
    at: j.instant('at'),
    fare: switch (j.object('fare')) {
      null => null,
      final fare => Fare.fromJson(fare),
    },
    refundInr: j.whole('refundInr'),
    takenBy: j.text('takenBy'),
  );
}

enum BookingStatus {
  confirmed('Confirmed'),

  /// Everyone in the booking has reported to the leader.
  checkedIn('Checked in'),
  completed('Completed'),
  cancelled('Cancelled');

  const BookingStatus(this.label);

  final String label;
}

/// The days of a trip were changed after it was booked: what it was before, why,
/// and how long whoever booked may leave with all their money.
class TripMove {
  const TripMove({
    required this.start,
    required this.days,
    this.reason = '',
    required this.freeUntil,
  });

  /// The first day and the length it had.
  final DateTime start;
  final int days;
  final String reason;

  /// The last day to cancel and get everything back.
  final DateTime freeUntil;

  DateTime get end => start.plusDays(days - 1);

  Json toJson() => {
    'start': writeDate(start),
    'days': days,
    'reason': reason,
    'freeUntil': writeDate(freeUntil),
  };

  factory TripMove.fromJson(Json j) => TripMove(
    start: j.date('start'),
    days: j.whole('days', 1),
    reason: j.text('reason'),
    freeUntil: j.date('freeUntil'),
  );
}

class Booking {
  const Booking({
    required this.id,
    required this.code,
    required this.userId,
    required this.trekId,
    required this.batchId,
    required this.people,
    this.extras = const Extras(),
    required this.fare,
    this.status = BookingStatus.confirmed,
    this.paidWith = 'UPI',
    required this.createdAt,
    this.checkedInIds = const {},
    this.former = const [],
    this.cancelledAt,
    this.cancelledById,
    this.cancelReason = '',
    this.refundInr,
    this.moved,
  });

  /// Letters and digits that survive being read out over a bad phone line.
  static const codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  final String id;

  /// `TRK-XXXXX`, what people read out to the leader.
  final String code;
  final String userId;
  final String trekId;
  final String batchId;

  /// Everyone who has a seat now.
  final List<Participant> people;
  final Extras extras;

  /// What was paid for [people]. A seat that is given up takes its share along.
  final Fare fare;
  final BookingStatus status;
  final String paidWith;
  final DateTime createdAt;

  /// Participants the leader has checked in.
  final Set<String> checkedInIds;

  /// Who had a seat and is not coming any more, in the order they left.
  final List<FormerSeat> former;
  final DateTime? cancelledAt;

  /// Who cancelled: the person who booked, or the organiser. Null for bookings
  /// cancelled before this was kept.
  final String? cancelledById;

  /// What the organiser gave as the reason. When whoever booked cancelled it
  /// themselves, why they got all of it back, if that was not by the steps.
  final String cancelReason;

  /// What came back of [fare] when all of it was cancelled.
  final int? refundInr;

  /// The last time the organiser changed the days. Null when they are the ones
  /// that were booked.
  final TripMove? moved;

  int get heads => people.length;

  /// Everyone who has a seat or had one. Shared bills may still name the ones
  /// who are not coming any more.
  List<Participant> get everyoneEver => [...people, for (final seat in former) seat.person];

  /// How many seats were booked at first.
  int get headsBooked => heads + former.where((seat) => seat.wasGivenUp).length;

  /// What was paid at first, for seats that were given up later too.
  int get paidInr => fare.total + former.fold(0, (sum, seat) => sum + (seat.fare?.total ?? 0));

  /// Everything that has come back so far.
  int get returnedInr =>
      (isCancelled ? refundInr ?? 0 : 0) + former.fold(0, (sum, seat) => sum + seat.refundInr);

  /// Whether the person who booked has a seat themselves. People also book for
  /// their children or for friends.
  bool get bookerGoes => people.any((person) => person.isSelf);

  /// Whether the person who booked was there when the trek set out, and it is
  /// over now.
  bool get bookerWalked =>
      status == BookingStatus.completed &&
      people.any((person) => person.isSelf && checkedInIds.contains(person.id));

  /// Whether somebody else gave these seats up for the person who booked.
  bool get cancelledByOther => cancelledById != null && cancelledById != userId;

  bool get isCancelled => status == BookingStatus.cancelled;

  bool get everyoneIn => people.every((person) => checkedInIds.contains(person.id));

  /// Whose name goes on the boarding pass.
  String get leadName {
    for (final person in people) {
      if (person.isSelf) return person.name;
    }
    return people.isEmpty ? '' : people.first.name;
  }

  Booking copyWith({
    List<Participant>? people,
    Extras? extras,
    Fare? fare,
    BookingStatus? status,
    String? paidWith,
    Set<String>? checkedInIds,
    List<FormerSeat>? former,
    DateTime? cancelledAt,
    String? cancelledById,
    String? cancelReason,
    int? refundInr,
    TripMove? moved,
  }) => Booking(
    id: id,
    code: code,
    userId: userId,
    trekId: trekId,
    batchId: batchId,
    people: people ?? this.people,
    extras: extras ?? this.extras,
    fare: fare ?? this.fare,
    status: status ?? this.status,
    paidWith: paidWith ?? this.paidWith,
    createdAt: createdAt,
    checkedInIds: checkedInIds ?? this.checkedInIds,
    former: former ?? this.former,
    cancelledAt: cancelledAt ?? this.cancelledAt,
    cancelledById: cancelledById ?? this.cancelledById,
    cancelReason: cancelReason ?? this.cancelReason,
    refundInr: refundInr ?? this.refundInr,
    moved: moved ?? this.moved,
  );

  Json toJson() => {
    'id': id,
    'code': code,
    'userId': userId,
    'trekId': trekId,
    'batchId': batchId,
    'people': [for (final person in people) person.toJson()],
    'extras': extras.toJson(),
    'fare': fare.toJson(),
    'status': status.name,
    'paidWith': paidWith,
    'createdAt': writeInstant(createdAt),
    'checkedInIds': [...checkedInIds],
    'former': [for (final seat in former) seat.toJson()],
    'cancelledAt': cancelledAt == null ? null : writeInstant(cancelledAt!),
    'cancelledById': cancelledById,
    'cancelReason': cancelReason,
    'refundInr': refundInr,
    'moved': moved?.toJson(),
  };

  factory Booking.fromJson(Json j) => Booking(
    id: j.text('id'),
    code: j.text('code'),
    userId: j.text('userId'),
    trekId: j.text('trekId'),
    batchId: j.text('batchId'),
    people: j.objects('people', Participant.fromJson),
    extras: Extras.fromJson(j.object('extras') ?? const {}),
    fare: Fare.fromJson(j.object('fare') ?? const {}),
    status: enumNamed(BookingStatus.values, j['status'], BookingStatus.confirmed),
    paidWith: j.text('paidWith', 'UPI'),
    createdAt: j.instant('createdAt'),
    checkedInIds: j.texts('checkedInIds').toSet(),
    former: j.objects('former', FormerSeat.fromJson),
    cancelledAt: j.instantOrNull('cancelledAt'),
    cancelledById: j.textOrNull('cancelledById'),
    cancelReason: j.text('cancelReason'),
    refundInr: j.wholeOrNull('refundInr'),
    moved: switch (j.object('moved')) {
      null => null,
      final moved => TripMove.fromJson(moved),
    },
  );
}
