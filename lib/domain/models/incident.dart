import '../json.dart';
import '../role.dart';

enum IncidentKind {
  sos('SOS'),
  altitude('Altitude sickness'),
  injury('Injury'),
  lost('Lost or separated'),
  weather('Weather'),
  other('Something else');

  const IncidentKind(this.label);

  final String label;
}

enum Severity {
  low('Low'),
  medium('Medium'),
  high('High'),
  critical('Critical');

  const Severity(this.label);

  final String label;
}

/// An incident only ever moves forward through these.
enum IncidentStatus {
  raised('Raised'),
  acknowledged('Seen'),
  responding('Help on the way'),
  resolved('Resolved');

  const IncidentStatus(this.label);

  final String label;
}

class IncidentEvent {
  const IncidentEvent({
    required this.at,
    required this.byName,
    required this.byRole,
    required this.text,
    this.status,
  });

  final DateTime at;
  final String byName;
  final Role byRole;
  final String text;

  /// Set when this event moved the incident on; null for a plain note.
  final IncidentStatus? status;

  Json toJson() => {
    'at': writeInstant(at),
    'byName': byName,
    'byRole': byRole.name,
    'text': text,
    'status': status?.name,
  };

  factory IncidentEvent.fromJson(Json j) => IncidentEvent(
    at: j.instant('at'),
    byName: j.text('byName'),
    byRole: enumNamed(Role.values, j['byRole'], Role.explorer),
    text: j.text('text'),
    status: enumOrNull(IncidentStatus.values, j['status']),
  );
}

class Incident {
  const Incident({
    required this.id,
    required this.kind,
    required this.severity,
    required this.reporterId,
    required this.reporterName,
    this.trekId,
    this.batchId,
    this.lat,
    this.lng,
    this.altitudeM,
    this.note = '',
    this.aboutIds = const [],
    this.status = IncidentStatus.raised,
    this.events = const [],
    required this.createdAt,
    this.isDrill = false,
  });

  final String id;
  final IncidentKind kind;
  final Severity severity;
  final String reporterId;
  final String reporterName;
  final String? trekId;
  final String? batchId;

  /// Null when the phone had no fix. A missing position has to look missing:
  /// sending a rescue to a made-up one is worse than asking.
  final double? lat;
  final double? lng;
  final int? altitudeM;
  final String note;

  /// The participants it is about, when whoever raised it said so. Empty when
  /// nobody did: then the note is all there is to go by.
  final List<String> aboutIds;
  final IncidentStatus status;

  /// Oldest first.
  final List<IncidentEvent> events;
  final DateTime createdAt;

  /// Raised while the admin had drills switched on.
  final bool isDrill;

  bool get isOpen => status != IncidentStatus.resolved;

  bool get hasPosition => lat != null && lng != null;

  Incident copyWith({
    IncidentKind? kind,
    Severity? severity,
    String? trekId,
    String? batchId,
    double? lat,
    double? lng,
    int? altitudeM,
    String? note,
    List<String>? aboutIds,
    IncidentStatus? status,
    List<IncidentEvent>? events,
  }) => Incident(
    id: id,
    kind: kind ?? this.kind,
    severity: severity ?? this.severity,
    reporterId: reporterId,
    reporterName: reporterName,
    trekId: trekId ?? this.trekId,
    batchId: batchId ?? this.batchId,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    altitudeM: altitudeM ?? this.altitudeM,
    note: note ?? this.note,
    aboutIds: aboutIds ?? this.aboutIds,
    status: status ?? this.status,
    events: events ?? this.events,
    createdAt: createdAt,
    isDrill: isDrill,
  );

  Json toJson() => {
    'id': id,
    'kind': kind.name,
    'severity': severity.name,
    'reporterId': reporterId,
    'reporterName': reporterName,
    'trekId': trekId,
    'batchId': batchId,
    'lat': lat,
    'lng': lng,
    'altitudeM': altitudeM,
    'note': note,
    'aboutIds': aboutIds,
    'status': status.name,
    'events': [for (final event in events) event.toJson()],
    'createdAt': writeInstant(createdAt),
    'isDrill': isDrill,
  };

  factory Incident.fromJson(Json j) => Incident(
    id: j.text('id'),
    kind: enumNamed(IncidentKind.values, j['kind'], IncidentKind.other),
    severity: enumNamed(Severity.values, j['severity'], Severity.high),
    reporterId: j.text('reporterId'),
    reporterName: j.text('reporterName'),
    trekId: j.textOrNull('trekId'),
    batchId: j.textOrNull('batchId'),
    lat: j.realOrNull('lat'),
    lng: j.realOrNull('lng'),
    altitudeM: j.wholeOrNull('altitudeM'),
    note: j.text('note'),
    aboutIds: j.texts('aboutIds'),
    // An unreadable status stays on the desk until someone looks at it.
    status: enumNamed(IncidentStatus.values, j['status'], IncidentStatus.raised),
    events: j.objects('events', IncidentEvent.fromJson),
    createdAt: j.instant('createdAt'),
    isDrill: j.flag('isDrill'),
  );
}
