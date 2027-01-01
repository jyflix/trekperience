import '../json.dart';
import 'fare.dart';

class Participant {
  const Participant({
    this.id = '',
    required this.name,
    required this.age,
    this.phone = '',
    this.bloodGroup,
    this.isSelf = false,
  });

  /// Given by the store when the booking is made.
  final String id;
  final String name;
  final int age;
  final String phone;
  final String? bloodGroup;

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
    isSelf: isSelf ?? this.isSelf,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'age': age,
    'phone': phone,
    'bloodGroup': bloodGroup,
    'isSelf': isSelf,
  };

  factory Participant.fromJson(Json j) => Participant(
    id: j.text('id'),
    name: j.text('name'),
    age: j.whole('age'),
    phone: j.text('phone'),
    bloodGroup: j.textOrNull('bloodGroup'),
    isSelf: j.flag('isSelf'),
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
    this.cancelledAt,
    this.refundInr,
  });

  /// Letters and digits that survive being read out over a bad phone line.
  static const codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  final String id;

  /// `TRK-XXXXX`, what people read out to the leader.
  final String code;
  final String userId;
  final String trekId;
  final String batchId;
  final List<Participant> people;
  final Extras extras;
  final Fare fare;
  final BookingStatus status;
  final String paidWith;
  final DateTime createdAt;

  /// Participants the leader has checked in.
  final Set<String> checkedInIds;
  final DateTime? cancelledAt;
  final int? refundInr;

  int get heads => people.length;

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
    DateTime? cancelledAt,
    int? refundInr,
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
    cancelledAt: cancelledAt ?? this.cancelledAt,
    refundInr: refundInr ?? this.refundInr,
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
    'cancelledAt': cancelledAt == null ? null : writeInstant(cancelledAt!),
    'refundInr': refundInr,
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
    cancelledAt: j.instantOrNull('cancelledAt'),
    refundInr: j.wholeOrNull('refundInr'),
  );
}
