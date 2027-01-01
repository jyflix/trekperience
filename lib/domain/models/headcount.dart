import '../json.dart';

/// A leader going through their people and seeing each one.
class Headcount {
  const Headcount({
    required this.id,
    required this.batchId,
    required this.at,
    required this.byId,
    required this.total,
    this.missing = const [],
    this.missingIds = const [],
  });

  final String id;
  final String batchId;
  final DateTime at;

  /// The leader who counted.
  final String byId;

  /// How many should have been there.
  final int total;

  /// The names of those who were not seen.
  final List<String> missing;

  /// The same people by their ids, in the same order. Empty in a count from
  /// before the app kept them.
  final List<String> missingIds;

  int get here => total - missing.length;

  bool get everyoneHere => missing.isEmpty;

  Json toJson() => {
    'id': id,
    'batchId': batchId,
    'at': writeInstant(at),
    'byId': byId,
    'total': total,
    'missing': missing,
    'missingIds': missingIds,
  };

  factory Headcount.fromJson(Json j) => Headcount(
    id: j.text('id'),
    batchId: j.text('batchId'),
    at: j.instant('at'),
    byId: j.text('byId'),
    total: j.whole('total'),
    missing: j.texts('missing'),
    missingIds: j.texts('missingIds'),
  );
}
