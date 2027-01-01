import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/audit.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../data/store/journal.dart';
import '../../data/store/posts.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Something somebody did, on one line.
typedef Deed = ({DateTime at, IconData icon, String text, String? route});

/// What one person has done in the app, for the admin who has to decide
/// something about them.
///
/// Health notes, readings and emergency contacts are left out on purpose: no
/// decision here rests on them.
class PersonRecord {
  const PersonRecord({
    required this.walked,
    required this.ahead,
    required this.led,
    required this.leading,
    required this.selling,
    required this.listed,
    required this.posts,
    required this.takenDown,
    required this.incidents,
    required this.deeds,
  });

  /// Treks finished, as their own passport counts them. A booking alone says
  /// nothing: they may not have turned up, or only their friends went.
  final int walked;

  /// Trips booked and still to come, or being walked now.
  final List<Trip> ahead;

  /// Batches led to the end.
  final List<Batch> led;

  /// Batches they are in charge of from today on, the one on the trail first.
  final List<Batch> leading;

  /// Batches that run under their company's name and are not over.
  final List<Batch> selling;

  /// Treks they have put on the map.
  final List<Trek> listed;
  final int posts;
  final int takenDown;
  final int incidents;

  /// Everything above with a date to it, newest first.
  final List<Deed> deeds;

  /// The batch they are out with right now, leading it or walking in it.
  Batch? get onTrail {
    for (final batch in [
      ...leading,
      for (final trip in ahead)
        if (_cameAlong(trip.booking)) trip.batch,
    ]) {
      if (_isOut(batch)) return batch;
    }
    return null;
  }

  /// Batches they have yet to lead.
  List<Batch> get leadingLater => leading.where((batch) => !_isOut(batch)).toList();

  /// Trips that have yet to start.
  List<Trip> get booked => ahead.where((trip) => !_isOut(trip.batch)).toList();

  /// Not when only their friends went, or when they never turned up.
  static bool _cameAlong(Booking booking) =>
      booking.people.any((person) => person.isSelf && booking.checkedInIds.contains(person.id));

  static bool _isOut(Batch batch) => batch.status == BatchStatus.onTrail;
}

/// Who paused an account, when, and the reason they gave.
typedef Suspension = ({DateTime at, String byName, String why});

/// Read from the record of what admins did, which goes by name. Null when it
/// does not say, or when two people share the name.
final suspensionProvider = Provider.family<Suspension?, String>((ref, userId) {
  final user = ref.watch(userByIdProvider(userId));
  if (user == null || !user.suspended) return null;
  if (ref.watch(usersProvider).where((other) => other.name == user.name).length > 1) return null;
  final words = 'Suspended ${user.name}';
  for (final entry in ref.watch(auditProvider)) {
    if (entry.text == words) return (at: entry.at, byName: entry.actorName, why: '');
    if (entry.text.startsWith('$words: ')) {
      return (at: entry.at, byName: entry.actorName, why: entry.text.substring(words.length + 2));
    }
  }
  return null;
});

final personRecordProvider = Provider.family<PersonRecord, String>((ref, userId) {
  final today = ref.watch(todayProvider);
  Trek? trekOf(String? id) => id == null ? null : ref.watch(trekByIdProvider(id));
  String nameOf(String? trekId) => trekOf(trekId)?.name ?? 'a trek that is gone';

  final trips = <Trip>[];
  final deeds = <Deed>[];
  for (final booking in ref.watch(bookingsProvider)) {
    if (booking.userId != userId) continue;
    final batch = ref.watch(batchByIdProvider(booking.batchId));
    final trek = trekOf(booking.trekId);
    if (batch == null || trek == null) continue;
    trips.add(Trip(booking: booking, batch: batch, trek: trek));
    final who = booking.headsBooked == 1 ? '' : ' for ${booking.headsBooked}';
    deeds.add((
      at: booking.createdAt,
      icon: Icons.confirmation_number_outlined,
      text: 'Booked ${trek.name}$who, ${Format.range(batch.start, batch.end)}',
      route: null,
    ));
    if (booking.cancelledAt case final at?) {
      final by = booking.cancelledByOther
          ? ref.watch(userByIdProvider(booking.cancelledById!))
          : null;
      deeds.add((
        at: at,
        icon: Icons.event_busy_outlined,
        // Nobody is held to what somebody else did.
        text:
            '${!booking.cancelledByOther ? 'Cancelled' : '${by?.name ?? 'The organiser'} cancelled their booking,'} '
            '${trek.name}, ${Format.range(batch.start, batch.end)}'
            // Why they got everything back, if that was not by the steps.
            '${booking.cancelledByOther || booking.cancelReason.isEmpty ? '' : '. ${booking.cancelReason}'}',
        route: null,
      ));
    }
  }

  final batches = [
    for (final batch in ref.watch(batchesProvider))
      if (batch.leaderId == userId && batch.status != BatchStatus.cancelled) batch,
  ]..sort((a, b) => a.start.compareTo(b.start));
  for (final batch in batches) {
    if (today.daysUntil(batch.start) > 0) continue;
    deeds.add((
      at: batch.start,
      icon: Icons.flag_outlined,
      text:
          '${batch.status == BatchStatus.onTrail ? 'Is leading' : 'Led'} '
          '${nameOf(batch.trekId)}, ${Format.range(batch.start, batch.end)}',
      route: null,
    ));
  }

  var posts = 0, takenDown = 0;
  for (final post in ref.watch(postsProvider)) {
    if (post.authorId != userId) continue;
    posts++;
    if (post.hidden) takenDown++;
    deeds.add((
      at: post.at,
      icon: Icons.local_fire_department_outlined,
      text: '${post.hidden ? 'Wrote a post that was taken down' : 'Wrote'}: “${_short(post.text)}”',
      route: Routes.post(post.id),
    ));
  }

  var incidents = 0;
  for (final incident in ref.watch(visibleIncidentsProvider)) {
    if (incident.reporterId != userId) continue;
    incidents++;
    deeds.add((
      at: incident.createdAt,
      icon: Icons.emergency_outlined,
      text:
          '${incident.isDrill ? 'Drill: raised' : 'Raised'} ${incident.kind.label} on '
          '${nameOf(incident.trekId)}',
      route: Routes.incident(incident.id),
    ));
  }

  for (final approval in ref.watch(approvalsProvider)) {
    if (approval.userId != userId) continue;
    deeds.add((
      at: approval.submittedAt,
      icon: Icons.fact_check_outlined,
      text: switch (approval.kind) {
        ApprovalKind.leaderRole => 'Asked to be a trek leader',
        ApprovalKind.organiserRole => 'Asked to be an organiser',
        ApprovalKind.trekListing => 'Sent in ${nameOf(approval.trekId)}',
      },
      route: null,
    ));
  }

  final kept = trips.where((trip) => !trip.booking.isCancelled);
  return PersonRecord(
    walked: Passport.of(userId, ref.watch(journalProvider), ref.watch(treksProvider)).totals.treks,
    ahead: kept.where((trip) => trip.isAhead(today)).toList()
      ..sort((a, b) => a.batch.start.compareTo(b.batch.start)),
    led: batches.where((batch) => batch.isOver).toList(),
    leading: batches.where((batch) => !batch.isOver).toList(),
    selling: [
      for (final batch in ref.watch(batchesProvider))
        if (batch.organiserId == userId && !batch.isOver) batch,
    ]..sort((a, b) => a.start.compareTo(b.start)),
    listed: [
      for (final trek in ref.watch(treksProvider))
        if (trek.organiserId == userId) trek,
    ],
    posts: posts,
    takenDown: takenDown,
    incidents: incidents,
    deeds: deeds..sort((a, b) => b.at.compareTo(a.at)),
  );
});

String _short(String text) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return line.length <= 60 ? line : '${line.substring(0, 58).trimRight()}…';
}
