import '../json.dart';

enum ApprovalKind {
  leaderRole('Trek leader'),
  organiserRole('Organiser'),
  trekListing('New trek');

  const ApprovalKind(this.label);

  final String label;
}

enum Decision {
  pending('Pending'),
  approved('Approved'),
  rejected('Rejected');

  const Decision(this.label);

  final String label;
}

/// Something an admin has to say yes or no to.
class Approval {
  const Approval({
    required this.id,
    required this.kind,
    required this.userId,
    this.trekId,
    this.company,
    this.note = '',
    this.documents = const [],
    required this.submittedAt,
    this.decision = Decision.pending,
    this.decidedById,
    this.decidedAt,
    this.reason = '',
  });

  final String id;
  final ApprovalKind kind;

  /// Who asked.
  final String userId;

  /// Set for [ApprovalKind.trekListing].
  final String? trekId;

  /// Trading name, for [ApprovalKind.organiserRole].
  final String? company;
  final String note;

  /// Names of the papers they say they hold: "Basic Mountaineering Course,
  /// NIM", "GST registration".
  final List<String> documents;
  final DateTime submittedAt;
  final Decision decision;
  final String? decidedById;
  final DateTime? decidedAt;
  final String reason;

  bool get isPending => decision == Decision.pending;

  Approval decided({
    required bool approved,
    required String byId,
    required DateTime at,
    String reason = '',
  }) => Approval(
    id: id,
    kind: kind,
    userId: userId,
    trekId: trekId,
    company: company,
    note: note,
    documents: documents,
    submittedAt: submittedAt,
    decision: approved ? Decision.approved : Decision.rejected,
    decidedById: byId,
    decidedAt: at,
    reason: reason,
  );

  Json toJson() => {
    'id': id,
    'kind': kind.name,
    'userId': userId,
    'trekId': trekId,
    'company': company,
    'note': note,
    'documents': documents,
    'submittedAt': writeInstant(submittedAt),
    'decision': decision.name,
    'decidedById': decidedById,
    'decidedAt': decidedAt == null ? null : writeInstant(decidedAt!),
    'reason': reason,
  };

  factory Approval.fromJson(Json j) => Approval(
    id: j.text('id'),
    kind: enumNamed(ApprovalKind.values, j['kind'], ApprovalKind.trekListing),
    userId: j.text('userId'),
    trekId: j.textOrNull('trekId'),
    company: j.textOrNull('company'),
    note: j.text('note'),
    documents: j.texts('documents'),
    submittedAt: j.instant('submittedAt'),
    decision: enumNamed(Decision.values, j['decision'], Decision.pending),
    decidedById: j.textOrNull('decidedById'),
    decidedAt: j.instantOrNull('decidedAt'),
    reason: j.text('reason'),
  );
}
