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
/// How far a call has come. None of the words says that somebody is coming: the
/// app only knows that it was answered.
enum IncidentStatus {
  raised('Noted'),
  acknowledged('Seen'),
  responding('Answered'),
  resolved('Closed');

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
    this.positionAt,
    this.positionWithinM,
    this.altitudeM,
    this.note = '',
    this.aboutIds = const [],
    this.aboutNames = const [],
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

  /// When the phone was there, and to within how many metres. Show the hour
  /// with the position: people move on.
  final DateTime? positionAt;
  final int? positionWithinM;
  final int? altitudeM;
  final String note;

  /// The participants it is about, when whoever raised it said so. Empty when
  /// nobody did: then the note is all there is to go by.
  final List<String> aboutIds;

  /// Their names, kept like [reporterName], so that everyone who hears of it
  /// reads the same one.
  final List<String> aboutNames;
  final IncidentStatus status;

  /// Oldest first.
  final List<IncidentEvent> events;
  final DateTime createdAt;

  /// Raised while the admin had drills switched on.
  final bool isDrill;

  /// Who needs help: the people it is about, or whoever raised it when they
  /// said nobody else.
  String get who => switch (aboutNames) {
    [] => reporterName,
    [final one] => one,
    [final one, final other] => '$one and $other',
    [final one, ...final others] => '$one and ${others.length} others',
  };

  /// Whether somebody raised it about other people.
  bool get isAboutOthers => who != reporterName;

  bool get isOpen => status != IncidentStatus.resolved;

  bool get hasPosition => lat != null && lng != null;

  /// The same with a newer position. What goes with the old one goes with it:
  /// a height from two hours ago does not belong to the place they are at now.
  Incident movedTo({
    required double lat,
    required double lng,
    DateTime? at,
    int? withinM,
    int? altitudeM,
  }) => Incident(
    id: id,
    kind: kind,
    severity: severity,
    reporterId: reporterId,
    reporterName: reporterName,
    trekId: trekId,
    batchId: batchId,
    lat: lat,
    lng: lng,
    positionAt: at,
    positionWithinM: withinM,
    altitudeM: altitudeM,
    note: note,
    aboutIds: aboutIds,
    aboutNames: aboutNames,
    status: status,
    events: events,
    createdAt: createdAt,
    isDrill: isDrill,
  );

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
    List<String>? aboutNames,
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
    positionAt: positionAt,
    positionWithinM: positionWithinM,
    altitudeM: altitudeM ?? this.altitudeM,
    note: note ?? this.note,
    aboutIds: aboutIds ?? this.aboutIds,
    aboutNames: aboutNames ?? this.aboutNames,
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
    'positionAt': positionAt == null ? null : writeInstant(positionAt!),
    'positionWithinM': positionWithinM,
    'altitudeM': altitudeM,
    'note': note,
    'aboutIds': aboutIds,
    'aboutNames': aboutNames,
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
    positionAt: j.instantOrNull('positionAt'),
    positionWithinM: j.wholeOrNull('positionWithinM'),
    altitudeM: j.wholeOrNull('altitudeM'),
    note: j.text('note'),
    aboutIds: j.texts('aboutIds'),
    aboutNames: j.texts('aboutNames'),
    // An unreadable status stays on the desk until someone looks at it.
    status: enumNamed(IncidentStatus.values, j['status'], IncidentStatus.raised),
    events: j.objects('events', IncidentEvent.fromJson),
    createdAt: j.instant('createdAt'),
    isDrill: j.flag('isDrill'),
  );
}
