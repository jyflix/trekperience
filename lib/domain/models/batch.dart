import '../dates.dart';
import '../json.dart';

enum BatchStatus {
  open('Open'),
  onTrail('On trail'),
  completed('Completed'),
  cancelled('Cancelled');

  const BatchStatus(this.label);

  final String label;
}

/// One departure of a trek: a date, a price, a group and the person leading it.
class Batch {
  const Batch({
    required this.id,
    required this.trekId,
    required this.organiserId,
    this.leaderId,
    required this.start,
    required this.days,
    required this.capacity,
    this.offlineSeats = 0,
    required this.priceInr,
    this.status = BatchStatus.open,
    required this.meetingPoint,
    this.reportAt = '06:30',
    this.note = '',
  });

  final String id;
  final String trekId;
  final String organiserId;
  final String? leaderId;

  /// The reporting date. Only the calendar day matters.
  final DateTime start;
  final int days;
  final int capacity;

  /// Seats sold over the phone or by an agent, outside the app.
  final int offlineSeats;

  /// Per person, before extras and GST.
  final int priceInr;
  final BatchStatus status;
  final String meetingPoint;

  /// When to report on the first morning, "06:30". [reportsAt] is easier to use.
  final String reportAt;
  final String note;

  /// The place in "Base office, Lohajung", which is what fits on a milestone
  /// and what a map can find.
  String get meetingPlace => meetingPoint.split(',').last.trim();

  /// The last day on the trail.
  DateTime get end => start.plusDays(days - 1);

  /// The moment everyone is expected at the meeting point.
  DateTime get reportsAt {
    final parts = [for (final part in reportAt.split(':')) int.tryParse(part) ?? 0];
    return DateTime(start.year, start.month, start.day, parts[0], parts.length > 1 ? parts[1] : 0);
  }

  /// Which day of the trek [when] is, or null before it starts and after it
  /// ends.
  int? dayNumberOn(DateTime when) {
    final day = start.daysUntil(when) + 1;
    return day >= 1 && day <= days ? day : null;
  }

  bool overlaps(Batch other) => end.daysUntil(other.start) <= 0 && start.daysUntil(other.end) >= 0;

  /// Whether it starts and ends on the same days as [other].
  bool hasDaysOf(Batch other) => start.isSameDay(other.start) && days == other.days;

  /// Nobody can join, change or cancel a batch that is over.
  bool get isOver => status == BatchStatus.completed || status == BatchStatus.cancelled;

  Batch copyWith({
    String? id,
    String? trekId,
    String? organiserId,
    String? leaderId,
    DateTime? start,
    int? days,
    int? capacity,
    int? offlineSeats,
    int? priceInr,
    BatchStatus? status,
    String? meetingPoint,
    String? reportAt,
    String? note,
  }) => Batch(
    id: id ?? this.id,
    trekId: trekId ?? this.trekId,
    organiserId: organiserId ?? this.organiserId,
    leaderId: leaderId ?? this.leaderId,
    start: start ?? this.start,
    days: days ?? this.days,
    capacity: capacity ?? this.capacity,
    offlineSeats: offlineSeats ?? this.offlineSeats,
    priceInr: priceInr ?? this.priceInr,
    status: status ?? this.status,
    meetingPoint: meetingPoint ?? this.meetingPoint,
    reportAt: reportAt ?? this.reportAt,
    note: note ?? this.note,
  );

  /// [copyWith] cannot say "no leader", so this does.
  Batch withoutLeader() => Batch(
    id: id,
    trekId: trekId,
    organiserId: organiserId,
    start: start,
    days: days,
    capacity: capacity,
    offlineSeats: offlineSeats,
    priceInr: priceInr,
    status: status,
    meetingPoint: meetingPoint,
    reportAt: reportAt,
    note: note,
  );

  Json toJson() => {
    'id': id,
    'trekId': trekId,
    'organiserId': organiserId,
    'leaderId': leaderId,
    'start': writeDate(start),
    'days': days,
    'capacity': capacity,
    'offlineSeats': offlineSeats,
    'priceInr': priceInr,
    'status': status.name,
    'meetingPoint': meetingPoint,
    'reportAt': reportAt,
    'note': note,
  };

  factory Batch.fromJson(Json j) => Batch(
    id: j.text('id'),
    trekId: j.text('trekId'),
    organiserId: j.text('organiserId'),
    leaderId: j.textOrNull('leaderId'),
    start: j.date('start'),
    days: j.whole('days', 1),
    capacity: j.whole('capacity'),
    offlineSeats: j.whole('offlineSeats'),
    priceInr: j.whole('priceInr'),
    // A status we cannot read must not take money for a seat.
    status: enumNamed(BatchStatus.values, j['status'], BatchStatus.cancelled),
    meetingPoint: j.text('meetingPoint'),
    reportAt: j.text('reportAt', '06:30'),
    note: j.text('note'),
  );
}
