import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../data/store/revenue.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'departures.dart';

/// What a line on the organiser's list is about, the most pressing first.
enum NeedKind {
  incident,

  /// The trail has been shut, and people still have seats.
  closed,

  /// Should have set off, or should be back.
  overdue,
  leader,

  /// Few or no bookings, and little time left.
  empty,
  refused,

  // From here on it is somebody else's turn.

  /// Nobody can book a trek, because it is paused or booking is closed.
  stopped,
  inReview,
  payout;

  bool get isWaiting => index >= stopped.index;
}

/// One thing to deal with, and where that is done.
@immutable
class Need {
  const Need(
    this.kind, {
    required this.title,
    required this.detail,
    required this.route,
    this.batchId,
  });

  final NeedKind kind;
  final String title;
  final String detail;
  final String route;

  /// The batch it is about. Its sheet has everything that can be done, while
  /// [route] leads to the form, where nothing can be shared, started or closed.
  final String? batchId;
}

/// A batch this close should have a leader by now.
const leaderWindowDays = 60;

/// A batch this close with this few seats sold needs a push.
const emptyWindowDays = 30;
const emptyShare = .34;

/// Payouts further off than this are only on the payouts screen.
const payoutWindowDays = 10;

/// What the signed-in organiser has to do, then what they are waiting for.
final needsProvider = Provider<List<Need>>((ref) {
  final books = ref.watch(booksProvider);
  final now = ref.watch(clockProvider)();
  return needsOf(
    departures: ref.watch(departuresProvider),
    stopped: ref.watch(stoppedSalesProvider),
    incidents: ref.watch(visibleIncidentsProvider),
    approvals: ref.watch(myApprovalsProvider),
    payouts: nextPayouts(books.batches, books.bookings, now),
    trekOf: (id) => ref.watch(trekByIdProvider(id)),
    freeLeaders: (batchId) => [
      for (final option in ref.watch(leaderOptionsProvider(batchId)))
        if (option.busyWith == null) option,
    ].length,
    wasWalked: (batchId) => ref.watch(wasWalkedProvider(batchId)),
    now: now,
  );
});

List<Need> needsOf({
  required List<Departure> departures,
  required List<StoppedSale> stopped,
  required List<Incident> incidents,
  required List<Approval> approvals,
  required List<Payout> payouts,
  required Trek? Function(String id) trekOf,
  required int Function(String batchId) freeLeaders,
  required bool Function(String batchId) wasWalked,
  required DateTime now,
}) => [
  for (final incident in incidents)
    if (incident.isOpen) _incident(incident, trekOf(incident.trekId ?? ''), now),
  for (final d in departures)
    if (d.isAhead && d.trek.isClosed && !wasWalked(d.batch.id)) _closed(d),
  for (final d in departures) ?_overdue(d, now, walked: wasWalked(d.batch.id)),
  ?_leaders(departures, freeLeaders, now),
  for (final d in departures)
    // Nobody can be won for a date that nobody can book.
    if (_isEmptySoon(d, now) && !stopped.any((it) => it.stopsSaleOf(d))) _empty(d, now),
  for (final listing in listingsOf(approvals, trekOf))
    if (listing.trek.status == TrekStatus.rejected) _refused(listing),
  for (final it in stopped)
    Need(
      NeedKind.stopped,
      title: it.stop.title(it.trek),
      detail: it.inWords,
      route: Routes.batches,
    ),
  for (final listing in listingsOf(approvals, trekOf))
    if (listing.trek.status == TrekStatus.inReview) _inReview(listing, now),
  for (final payout in payouts.take(1))
    if (now.daysUntil(payout.dueOn) <= payoutWindowDays)
      Need(
        NeedKind.payout,
        title: '${Format.inr(payout.amountInr)} on its way',
        detail:
            'For ${trekOf(payout.batch.trekId)?.name ?? 'a batch'}, '
            '${Format.range(payout.batch.start, payout.batch.end)}. '
            'Due ${whenInWords(now.daysUntil(payout.dueOn))}.',
        route: Routes.payouts,
      ),
];

Need _incident(Incident incident, Trek? trek, DateTime now) => Need(
  NeedKind.incident,
  title: trek == null ? incident.kind.label : '${incident.kind.label} on ${trek.name}',
  detail:
      '${incident.reporterName.split(' ').first} raised it '
      '${Format.ago(incident.createdAt, now)}. ${switch (incident.status) {
        IncidentStatus.raised => 'Nobody has answered yet.',
        IncidentStatus.acknowledged => 'It has been seen.',
        IncidentStatus.responding => 'It has been answered in the app.',
        IncidentStatus.resolved => 'It is resolved.',
      }}',
  route: Routes.incident(incident.id),
);

Need _closed(Departure d) => Need(
  NeedKind.closed,
  title: '${d.trek.name} has been closed',
  detail: d.heads == 0
      ? 'Your batch on ${Format.day(d.batch.start)} cannot run. Call it off.'
      : '${Format.plural(d.heads, 'person is', 'people are')} booked for '
            '${Format.day(d.batch.start)}. Call it off and they get everything back.',
  route: Routes.editBatch(d.batch.id),
  batchId: d.batch.id,
);

Need? _overdue(Departure d, DateTime now, {required bool walked}) {
  final toStart = now.daysUntil(d.batch.start), toEnd = now.daysUntil(d.batch.end);
  final name = d.trek.name;
  final (title, detail) = switch (d.batch.status) {
    // People were checked in, so nobody has to ask whether it ever left.
    BatchStatus.open when walked => _isItBack(d),
    BatchStatus.open when d.trek.isClosed => (null, ''),
    BatchStatus.open when toStart == 0 => (
      '$name leaves today',
      'They meet at ${d.batch.meetingPoint}, ${d.batch.reportTime}. Mark it when they set off.',
    ),
    BatchStatus.open when toStart < 0 => (
      'Has $name set off?',
      'It was due to leave on ${Format.day(d.batch.start)} and is still marked open.',
    ),
    BatchStatus.onTrail when toEnd < 0 => _isItBack(d),
    _ => (null, ''),
  };
  return title == null
      ? null
      : Need(
          NeedKind.overdue,
          title: title,
          detail: detail,
          route: Routes.editBatch(d.batch.id),
          batchId: d.batch.id,
        );
}

(String, String) _isItBack(Departure d) => (
  'Is ${d.trek.name} back?',
  'It was due back on ${Format.day(d.batch.end)}. Mark it completed to close the bookings.',
);

/// One line however many there are: they are all solved in the same place.
Need? _leaders(List<Departure> departures, int Function(String) freeLeaders, DateTime now) {
  final without = [
    for (final d in departures)
      if (d.needsLeader && !d.trek.isClosed)
        if (now.daysUntil(d.batch.start) case final days when days >= 0 && days <= leaderWindowDays)
          d,
  ];
  if (without.isEmpty) return null;
  final first = without.first;
  final days = now.daysUntil(first.batch.start);
  final free = freeLeaders(first.batch.id);
  final when = '${Format.day(first.batch.start)}, ${whenInWords(days)}.';
  final who = free == 0
      ? 'Nobody is free then.'
      : '${Format.plural(free, 'leader is', 'leaders are')} free then.';
  return Need(
    NeedKind.leader,
    title: without.length == 1
        ? '${first.trek.name} has no leader'
        : '${without.length} batches have no leader',
    detail: without.length == 1
        ? 'It leaves on $when $who'
        : 'The first is ${first.trek.name} on $when',
    route: Routes.assign,
  );
}

bool _isEmptySoon(Departure d, DateTime now) {
  final days = now.daysUntil(d.batch.start);
  return d.isAhead &&
      !d.trek.isClosed &&
      days > 0 &&
      days <= emptyWindowDays &&
      d.share < emptyShare;
}

Need _empty(Departure d, DateTime now) => Need(
  NeedKind.empty,
  title: d.sold == 0
      ? 'Nobody on ${d.trek.name} yet'
      : 'Only ${d.sold} of ${d.batch.capacity} on ${d.trek.name}',
  detail:
      'It leaves on ${Format.day(d.batch.start)}, '
      '${whenInWords(now.daysUntil(d.batch.start))}. Share the date or change the price.',
  route: Routes.editBatch(d.batch.id),
  batchId: d.batch.id,
);

Need _refused(Listing listing) => Need(
  NeedKind.refused,
  title: '${listing.trek.name} was not approved',
  detail: listing.approval.reason.isEmpty
      ? 'Change it and send it in again.'
      : listing.approval.reason,
  route: Routes.catalogue,
);

Need _inReview(Listing listing, DateTime now) => Need(
  NeedKind.inReview,
  title: '${listing.trek.name} is in review',
  detail:
      'Sent in ${Format.ago(listing.approval.submittedAt, now)}. '
      'An admin decides whether it goes live.',
  route: Routes.catalogue,
);

/// A trek this organiser put forward, with the latest answer to it.
typedef Listing = ({Trek trek, Approval approval});

/// Every trek an organiser has sent in, newest request first and each one once.
List<Listing> listingsOf(Iterable<Approval> mine, Trek? Function(String id) trekOf) {
  final seen = <String>{};
  return [
    for (final approval in mine)
      if (approval.kind == ApprovalKind.trekListing && seen.add(approval.trekId ?? ''))
        if (trekOf(approval.trekId ?? '') case final trek?) (trek: trek, approval: approval),
  ];
}
