/// What the safety desk and the overview work out from the store: who needs an
/// answer, and who is on the trail.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/headcounts.dart';
import '../../data/store/incidents.dart';
import '../../data/store/roster.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Everything still open, in the order the desk should take it: what nobody has
/// answered comes first, and within that whoever has waited longest.
///
/// A drill never stands in front of a real call, but it does stand in front of
/// one that is being dealt with: an unanswered drill is a failed drill.
final deskIncidentsProvider = Provider<List<Incident>>(
  (ref) => [
    for (final incident in ref.watch(visibleIncidentsProvider))
      if (incident.isOpen) incident,
  ]..sort(byDeskOrder),
);

int byDeskOrder(Incident a, Incident b) {
  if (a.isUnanswered != b.isUnanswered) return a.isUnanswered ? -1 : 1;
  if (a.isDrill != b.isDrill) return a.isDrill ? 1 : -1;
  return a.createdAt.compareTo(b.createdAt);
}

/// The last real one, open or closed. Null when there has never been any.
final lastIncidentProvider = Provider<Incident?>((ref) {
  Incident? last;
  for (final incident in ref.watch(visibleIncidentsProvider)) {
    if (incident.isDrill) continue;
    if (last == null || incident.createdAt.isAfter(last.createdAt)) last = incident;
  }
  return last;
});

/// The one line an admin reads first, and a second one that puts it in place.
(String, String) deskVerdict(List<Incident> open, Incident? last, DateTime now) {
  if (open.isEmpty) {
    return (
      'No open incidents',
      last == null ? 'None so far' : 'The last one was ${Format.ago(last.createdAt, now)}',
    );
  }
  final waiting = open.where((incident) => incident.isUnanswered).length;
  return switch (waiting) {
    0 => (
      Format.plural(open.length, 'open incident'),
      open.length == 1 ? 'Somebody is on it' : 'Somebody is on each of them',
    ),
    1 => ('A call is not answered', '${Format.plural(open.length, 'incident')} open'),
    _ => ('$waiting calls are not answered', '${Format.plural(open.length, 'incident')} open'),
  };
}

extension StatusWords on IncidentStatus {
  /// For a few letters of room on the map.
  String get short => switch (this) {
    IncidentStatus.raised => 'not answered',
    IncidentStatus.acknowledged => 'seen',
    IncidentStatus.responding => 'help on the way',
    IncidentStatus.resolved => 'closed',
  };
}

extension IncidentWords on Incident {
  /// Nobody has as much as looked at it.
  bool get isUnanswered => status == IncidentStatus.raised;

  /// The latest step somebody took with it, and who took it.
  IncidentEvent? get lastStep {
    for (final event in events.reversed) {
      if (event.status != null) return event;
    }
    return null;
  }

  /// Where it happened, as far as anybody knows.
  String placeOf(Trek? trek, {bool feet = false}) => [
    trek?.name ?? 'Trek unknown',
    if (altitudeM case final altitude?) Format.altitude(altitude, feet: feet),
  ].join(', ');
}

/// A batch that is out right now, with what its leader last reported.
class TrailBatch {
  const TrailBatch({
    required this.batch,
    required this.trek,
    required this.leader,
    required this.day,
    required this.people,
    required this.roster,
    required this.headcount,
  });

  final Batch batch;
  final Trek trek;

  /// Null when nobody was put in charge.
  final AppUser? leader;

  /// Which day of the walk it is. Null when the dates are already over and
  /// nobody has closed the batch.
  final int? day;

  /// Everyone with a seat, sold in the app or outside it.
  final int people;

  /// Only those who booked in the app: the rest are names on the leader's paper.
  final List<RosterEntry> roster;
  final Headcount? headcount;

  int get checkedIn => roster.where((entry) => entry.checkedIn).length;

  /// Those whose last reading asks for another look.
  List<RosterEntry> get flagged => [
    for (final entry in roster)
      if (entry.latest?.needsAttention ?? false) entry,
  ];

  /// The last time the leader went round with the oximeter: when, and how many
  /// of the people who checked in were seen. Readings taken within a few hours
  /// of each other belong to one round.
  ({DateTime at, int done, int of})? get healthRound {
    final latest = [for (final entry in roster) ?entry.latest?.at];
    if (latest.isEmpty) return null;
    final at = latest.reduce((a, b) => a.isAfter(b) ? a : b);
    final done = latest.where((taken) => at.difference(taken).inHours < 4).length;
    return (at: at, done: done, of: checkedIn);
  }
}

/// The batches out right now, the one that left first on top.
final trailBatchesProvider = Provider<List<TrailBatch>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (final batch in ref.watch(batchesProvider))
      if (batch.status == BatchStatus.onTrail)
        if (ref.watch(trekByIdProvider(batch.trekId)) case final trek?)
          TrailBatch(
            batch: batch,
            trek: trek,
            leader: batch.leaderId == null ? null : ref.watch(userByIdProvider(batch.leaderId!)),
            day: batch.dayNumberOn(today),
            people: ref.watch(headsProvider(batch.id)) + batch.offlineSeats,
            roster: ref.watch(rosterProvider(batch.id)),
            headcount: ref.watch(batchHeadcountsProvider(batch.id)).firstOrNull,
          ),
  ]..sort((a, b) => a.batch.start.compareTo(b.batch.start));
});
