import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/fares.dart';
import 'package:trekperience/data/seed/seeder.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/revenue.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';

import '../domain/sample.dart';
import 'phone.dart';

/// Times the demo has to hold together at: the middle of every month, and the
/// awkward ones around midnight, month ends and a leap day.
final _moments = [
  for (var month = 1; month <= 12; month++) DateTime(2027, month, 15, 9, 20),
  DateTime(2027, 1, 1, 0, 5),
  DateTime(2027, 2, 28, 23, 59),
  DateTime(2028, 2, 29, 1),
  DateTime(2027, 6, 30, 12),
  DateTime(2027, 12, 31, 23, 59),
];

/// Small enough that half the months have nothing in season.
final _tiny = [
  ridge,
  ridge.copyWith(
    id: 'fort',
    name: 'Test Fort',
    region: TrekRegion.sahyadri,
    days: 2,
    bestMonths: const [11, 12, 1],
    itinerary: ridge.itinerary.take(2).toList(),
  ),
  ridge.copyWith(id: 'shut', region: TrekRegion.kashmir, access: Access.closed),
  ridge.copyWith(id: 'barred', access: Access.restricted),
];

void main() {
  group('the demo world holds together', () {
    for (final now in _moments) {
      test('on $now', () => _check(seedWorld(now), now, catalogTreks));
    }
    test('with a handful of treks', () {
      for (final now in _moments) {
        _check(seedWorld(now, catalog: _tiny), now, _tiny);
      }
    });
    test('with a single one', () {
      for (final now in _moments) {
        _check(seedWorld(now, catalog: const [ridge]), now, const [ridge]);
      }
    });
  });

  test('the same moment always gives the same world', () {
    final now = DateTime(2027, 1, 1, 9);
    expect(_written(seedWorld(now)), _written(seedWorld(now)));
  });

  group('the trek Stanzin leads', () {
    Trek himalayan(String id, Access access, {int days = 5}) =>
        ridge.copyWith(id: id, access: access, days: days, bestMonths: const [1]);
    final open = himalayan('open', Access.open);
    final seasonal = himalayan('seasonal', Access.seasonal);
    final permit = himalayan('permit', Access.permitOnly);
    final restricted = himalayan('restricted', Access.restricted);
    final closed = himalayan('closed', Access.closed);
    final short = himalayan('short', Access.open, days: 2);
    final later = himalayan('later', Access.open).copyWith(bestMonths: const [5]);
    final stroll = himalayan('stroll', Access.open, days: 1);

    String lead(List<Trek> treks) => seedWorld(
      DateTime(2027, 1, 15, 9),
      catalog: treks,
    ).batches.singleWhere((batch) => batch.status == BatchStatus.onTrail).trekId;

    test('is the easiest to get into that is in season', () {
      expect(lead([closed, restricted, permit, seasonal, open]), 'open');
      expect(lead([closed, restricted, permit, seasonal]), 'seasonal');
      expect(lead([closed, restricted, permit, short]), 'permit');
      expect(lead([closed, restricted, short, later]), 'short');
      expect(lead([closed, restricted, later, stroll]), 'later');
    });

    test('is a winter trek on New Year with the treks the app ships', () {
      final world = seedWorld(DateTime(2027, 1, 1, 9));
      final ids = [
        for (final batch in world.batches)
          if (batch.leaderId == DemoAccounts.leader && !batch.isOver) batch.trekId,
      ];
      final treks = {for (final trek in catalogTreks) trek.id: trek};
      for (final id in ids.take(2)) {
        expect(treks[id]!.region.isHimalayan, isTrue);
        expect(treks[id]!.isInSeason(1), isTrue);
        expect(treks[id]!.access, isNot(anyOf(Access.restricted, Access.closed)));
      }
    });
  });

  test('every demo account opens to something worth seeing', () {
    final phone = Phone(at: DateTime(2027, 1, 1, 9));

    phone.as(DemoAccounts.explorer);
    expect(TrailReady.of(phone.read(currentUserProvider)!).done, 0);
    expect(phone.read(unreadCountProvider), 2);

    phone.as(DemoAccounts.member);
    final trip = phone.read(nextTripProvider)!;
    expect(TrailReady.of(phone.read(currentUserProvider)!).complete, isTrue);
    expect(trip.daysToGo(phone.now), inInclusiveRange(6, 12));
    expect(trip.batch.leaderId, DemoAccounts.leader);
    expect(phone.read(packingProvider(trip.trek.id)).packed, isNotEmpty);
    expect(phone.read(passportProvider).stamps.length, greaterThanOrEqualTo(2));
    expect(phone.read(savedTreksProvider), isNotEmpty);
    expect(phone.read(unreadCountProvider), greaterThan(0));

    phone.as(DemoAccounts.leader);
    final out = phone.read(onTrailBatchProvider)!;
    final roster = phone.read(rosterProvider(out.id));
    expect(roster, hasLength(11));
    expect(roster.where((entry) => !entry.checkedIn), isNotEmpty);
    expect(roster.where((entry) => entry.latest?.needsAttention ?? false), hasLength(1));
    expect(phone.read(batchHealthProvider(out.id)).map((r) => r.at.day).toSet(), hasLength(2));
    expect(phone.read(visibleIncidentsProvider).first.isOpen, isTrue);

    phone.as(DemoAccounts.organiser);
    expect(phone.read(myBatchesProvider).length, greaterThan(10));
    expect(phone.read(myBatchesProvider).any((b) => b.leaderId == null && !b.isOver), isTrue);
    expect(
      nextPayouts(phone.read(batchesProvider), phone.read(bookingsProvider), phone.now),
      isNotEmpty,
    );
    expect(phone.read(myApprovalsProvider).single.kind, ApprovalKind.trekListing);

    phone.as(DemoAccounts.admin);
    expect(phone.read(pendingApprovalsProvider), hasLength(5));
    expect(phone.read(visibleIncidentsProvider).where((i) => i.isOpen), hasLength(2));
    expect(phone.read(reportedPostsProvider), hasLength(2));
    expect(phone.read(hiddenPostsProvider), hasLength(1));
    expect(phone.read(activeAnnouncementsProvider), hasLength(1));
  });
}

String _written(SeedWorld world) => jsonEncode([
  for (final user in world.users) user.toJson(),
  for (final trek in world.treks) trek.toJson(),
  for (final batch in world.batches) batch.toJson(),
  for (final booking in world.bookings) booking.toJson(),
  for (final post in world.posts) post.toJson(),
  for (final report in world.trailReports) report.toJson(),
  for (final review in world.reviews) review.toJson(),
  for (final message in world.messages) message.toJson(),
  for (final incident in world.incidents) incident.toJson(),
  for (final approval in world.approvals) approval.toJson(),
  for (final notice in world.notices) notice.toJson(),
  for (final item in world.announcements) item.toJson(),
  for (final entry in world.audit) entry.toJson(),
  for (final reading in world.health) reading.toJson(),
  for (final count in world.headcounts) count.toJson(),
  for (final log in world.logs) log.toJson(),
  for (final expense in world.expenses) expense.toJson(),
  for (final MapEntry(:key, :value) in world.packing.entries) ['$key', value.toJson()],
  for (final MapEntry(:key, :value) in world.saved.entries) [key, ...value],
  for (final MapEntry(:key, :value) in world.training.entries) [key, ...value],
  world.lessons,
]);

void _check(SeedWorld world, DateTime now, List<Trek> catalog) {
  final users = {for (final user in world.users) user.id: user};
  final treks = {for (final trek in catalog) trek.id: trek};
  final batches = {for (final batch in world.batches) batch.id: batch};
  final bookings = {for (final booking in world.bookings) booking.id: booking};
  bool may(String userId, Permission permission) => RolePolicy.can(users[userId]!.role, permission);

  // Ids
  for (final ids in <Iterable<String>>[
    world.users.map((e) => e.id),
    [...treks.keys, ...world.treks.map((e) => e.id)],
    world.batches.map((e) => e.id),
    world.bookings.map((e) => e.id),
    world.bookings.map((e) => e.code),
    world.bookings.expand((e) => e.people).map((e) => e.id),
    world.posts.map((e) => e.id),
    world.posts.expand((e) => e.comments).map((e) => e.id),
    world.trailReports.map((e) => e.id),
    world.reviews.map((e) => e.id),
    world.messages.map((e) => e.id),
    world.incidents.map((e) => e.id),
    world.approvals.map((e) => e.id),
    world.notices.map((e) => e.id),
    world.audit.map((e) => e.id),
    world.health.map((e) => e.id),
    world.headcounts.map((e) => e.id),
    world.logs.map((e) => e.id),
    world.expenses.map((e) => e.id),
  ]) {
    expect(ids.toSet(), hasLength(ids.length));
  }

  // Time
  final happened = <(String, DateTime)>[
    for (final user in world.users) (user.id, user.joined),
    for (final booking in world.bookings) ...[
      (booking.id, booking.createdAt),
      if (booking.cancelledAt case final at?) (booking.id, at),
    ],
    for (final post in world.posts) ...[
      (post.id, post.at),
      for (final comment in post.comments) (comment.id, comment.at),
    ],
    for (final report in world.trailReports) (report.id, report.at),
    for (final review in world.reviews) (review.id, review.at),
    for (final message in world.messages) (message.id, message.at),
    for (final incident in world.incidents)
      for (final event in incident.events) (incident.id, event.at),
    for (final approval in world.approvals) ...[
      (approval.id, approval.submittedAt),
      if (approval.decidedAt case final at?) (approval.id, at),
    ],
    for (final notice in world.notices) (notice.id, notice.at),
    for (final item in world.announcements) (item.id, item.at),
    for (final entry in world.audit) (entry.id, entry.at),
    for (final reading in world.health) (reading.id, reading.at),
    for (final count in world.headcounts) (count.id, count.at),
    for (final log in world.logs) (log.id, log.startedAt.add(log.duration)),
    for (final expense in world.expenses) (expense.id, expense.at),
  ];
  for (final (id, at) in happened) {
    expect(at.isAfter(now), isFalse, reason: '$id happens at $at');
  }
  for (final incident in world.incidents) {
    final times = [for (final event in incident.events) event.at];
    expect(times, [...times]..sort(), reason: incident.id);
  }

  // Batches
  final reachable = {
    for (final trek in catalog)
      if (trek.access != Access.closed) trek.id,
  };
  final walkable = {
    for (final trek in catalog)
      if (trek.access != Access.closed && trek.access != Access.restricted) trek.id,
  };
  for (final batch in world.batches) {
    final trek = treks[batch.trekId]!;
    expect(batch.isOver ? reachable : walkable, contains(batch.trekId), reason: batch.id);
    expect(users[batch.organiserId]!.role, Role.organiser);
    if (batch.leaderId case final id?) expect(users[id]!.role, Role.leader);
    final heads = world.bookings
        .where((booking) => booking.batchId == batch.id && !booking.isCancelled)
        .fold(0, (sum, booking) => sum + booking.heads);
    expect(batch.offlineSeats + heads, lessThanOrEqualTo(batch.capacity), reason: batch.id);
    expect(batch.status == BatchStatus.completed, batch.end.isBefore(now.dateOnly));
    if (batch.status == BatchStatus.open) {
      expect(now.daysUntil(batch.start), inInclusiveRange(1, 150), reason: batch.id);
    }
    if (batch.leaderId != DemoAccounts.leader) {
      expect(trek.isInSeason(batch.start.month), isTrue, reason: batch.id);
    }
  }
  for (final a in world.batches) {
    for (final b in world.batches) {
      if (a.id == b.id || a.leaderId == null || a.leaderId != b.leaderId) continue;
      expect(a.overlaps(b), isFalse, reason: '${a.leaderId}: ${a.id} and ${b.id}');
    }
  }
  expect(
    {
      for (final batch in world.batches)
        if (batch.status == BatchStatus.open) batch.trekId,
    },
    containsAll([
      for (final trek in catalog)
        if (walkable.contains(trek.id) &&
            [for (var away = 3; away <= 150; away++) now.plusDays(away).month].any(trek.isInSeason))
          trek.id,
    ]),
  );

  // Nobody is told to be at a trailhead at the hour when the drive to it leaves.
  for (final batch in world.batches) {
    final trek = treks[batch.trekId]!;
    if (trek.driveFrom case final town?) {
      expect(batch.meetingPlace, town, reason: batch.id);
      if (trek.itinerary.first.hours >= 8) expect(batch.reportsAt.hour, 6, reason: batch.id);
    } else {
      expect(trek.base.name, startsWith(batch.meetingPlace), reason: batch.id);
    }
  }

  // The batch on the trail
  final trail = world.batches.singleWhere((batch) => batch.status == BatchStatus.onTrail);
  final onTrail = [
    for (final booking in world.bookings)
      if (booking.batchId == trail.id && !booking.isCancelled) booking,
  ];
  final walkers = {
    for (final booking in onTrail)
      for (final person in booking.people) person.id: person.name,
  };
  final arrived = {for (final booking in onTrail) ...booking.checkedInIds};
  expect(trail.dayNumberOn(now), 2);
  expect(trail.leaderId, DemoAccounts.leader);
  expect(trail.organiserId, DemoAccounts.organiser);
  expect(walkers, hasLength(11));
  expect(walkers.values.toSet(), hasLength(11));
  expect(arrived.length, inInclusiveRange(4, 10));

  // The one after that
  final next = ([
    for (final batch in world.batches)
      if (batch.leaderId == DemoAccounts.leader && batch.status == BatchStatus.open) batch,
  ]..sort((a, b) => a.start.compareTo(b.start))).first;
  expect(now.daysUntil(next.start), inInclusiveRange(6, 12));
  expect(next.organiserId, DemoAccounts.organiser);
  final hers = world.bookings.singleWhere(
    (booking) => booking.batchId == next.id && booking.userId == DemoAccounts.member,
  );
  expect(hers.status, BookingStatus.confirmed);

  // Bookings
  for (final booking in world.bookings) {
    final batch = batches[booking.batchId]!;
    expect(booking.trekId, batch.trekId, reason: booking.id);
    expect(may(booking.userId, Permission.bookTreks), isTrue, reason: booking.id);
    expect(booking.people, isNotEmpty);
    expect(booking.people.map((p) => p.id).toSet(), containsAll(booking.checkedInIds));
    expect(booking.createdAt.isBefore(batch.start), isTrue, reason: booking.id);
    expect(
      booking.fare.total,
      fareFor(batch, heads: booking.heads, extras: booking.extras).total,
      reason: booking.id,
    );
    if (!booking.isCancelled) {
      expect(booking.status == BookingStatus.completed, batch.status == BatchStatus.completed);
    } else {
      expect(
        booking.refundInr,
        RefundPolicy.refundFor(booking.fare.total, batch.start, booking.cancelledAt!),
      );
    }
  }

  // Health
  for (final reading in world.health) {
    expect(reading.batchId, trail.id);
    expect(reading.byId, DemoAccounts.leader);
    expect(walkers[reading.participantId], reading.participantName);
    expect(arrived, contains(reading.participantId));
  }
  expect(world.health.map((reading) => now.daysUntil(reading.at)).toSet(), {0, -1});
  expect({
    for (final reading in world.health)
      if (reading.among(world.health).needsAttention) reading.participantId,
  }, hasLength(1));

  expect(world.headcounts.single.batchId, trail.id);
  expect(world.headcounts.single.total, arrived.length);

  // The campfire
  expect(world.posts.where((post) => !post.hidden).length, greaterThanOrEqualTo(14));
  expect({for (final post in world.posts) post.kind}, {...PostKind.values});
  for (final post in world.posts) {
    expect(may(post.authorId, Permission.postStories), isTrue, reason: post.id);
    expect(users.keys, containsAll({...post.shabash, ...post.reports.keys}));
    if (post.trekId case final id?) expect(walkable, contains(id), reason: post.id);
    for (final comment in post.comments) {
      expect(may(comment.authorId, Permission.postStories), isTrue, reason: comment.id);
      expect(comment.at.isBefore(post.at), isFalse, reason: comment.id);
    }
    if (post.buddy case final plan?) {
      expect(now.daysUntil(plan.date), greaterThanOrEqualTo(0), reason: post.id);
      expect(plan.seatsLeft, greaterThanOrEqualTo(0));
      expect(users.keys, containsAll(plan.joined));
      expect(plan.joined, isNot(contains(post.authorId)));
    }
  }
  for (final report in world.trailReports) {
    final trek = treks[report.trekId]!;
    expect(may(report.authorId, Permission.reportTrail), isTrue, reason: report.id);
    expect(report.confirmedBy, isNot(contains(report.authorId)));
    expect(report.condition == TrailCondition.closed, trek.isClosed, reason: report.id);
    if (!trek.isClosed) expect(walkable, contains(trek.id), reason: report.id);
  }
  expect({
    for (final review in world.reviews) (review.authorId, review.trekId),
  }, hasLength(world.reviews.length));
  for (final review in world.reviews) {
    expect(may(review.authorId, Permission.reviewTreks), isTrue, reason: review.id);
    expect(treks.keys, contains(review.trekId));
    expect(review.rating, inInclusiveRange(1, 5));
  }
  for (final message in world.messages) {
    final batch = batches[message.batchId]!;
    final inRoom = {
      batch.organiserId,
      ?batch.leaderId,
      for (final booking in world.bookings)
        if (booking.batchId == batch.id && !booking.isCancelled) booking.userId,
    };
    expect(inRoom, contains(message.authorId), reason: message.id);
  }
  expect({for (final message in world.messages) message.batchId}, {trail.id, next.id});

  // The desk
  final incidents = world.incidents;
  expect(incidents.where((incident) => incident.isOpen), hasLength(2));
  expect(incidents.where((incident) => !incident.isOpen), hasLength(3));
  for (final incident in incidents) {
    expect(users.keys, contains(incident.reporterId));
    expect(incident.isOpen ? walkable : reachable, contains(incident.trekId));
    if (incident.batchId case final id?) expect(batches[id]!.trekId, incident.trekId);
    expect(incident.events.map((event) => event.status).nonNulls.last, incident.status);
  }
  final pending = world.approvals.where((approval) => approval.isPending);
  expect(pending, hasLength(5));
  expect({for (final approval in pending) approval.kind}, {...ApprovalKind.values});
  for (final approval in world.approvals) {
    final canAsk = approval.kind == ApprovalKind.trekListing
        ? Permission.submitTreks
        : Permission.applyForRole;
    if (approval.isPending) {
      expect(may(approval.userId, canAsk), isTrue, reason: approval.id);
    }
    if (approval.trekId case final id?) {
      final draft = world.treks.singleWhere((trek) => trek.id == id);
      expect(draft.status, TrekStatus.inReview);
      expect(draft.organiserId, approval.userId);
    }
  }
  expect(world.announcements.where((item) => item.active), hasLength(1));
  for (final entry in world.audit) {
    expect(entry.actorName, users[entry.actorId]!.name);
  }

  // Notices lead somewhere that exists and that the reader may open.
  final places = {
    for (final id in batches.keys) id,
    for (final id in bookings.keys) id,
    for (final trek in walkable) trek,
    for (final post in world.posts) post.id,
    for (final incident in incidents) incident.id,
    for (final log in world.logs) log.id,
  };
  for (final notice in world.notices) {
    expect(notice.userId == null, notice.roles != null, reason: notice.id);
    if (notice.userId case final id?) expect(users.keys, contains(id));
    final path = Uri.parse(notice.route!).pathSegments;
    final ids = path.where((part) => part.contains('-') || treks.containsKey(part)).toSet()
      ..remove('trail-ready');
    expect(places, containsAll(ids), reason: '${notice.title}: ${notice.route}');
    if (path.first == 'trips') expect(bookings[path[1]]!.userId, notice.userId);
  }

  // Logs
  for (final log in world.logs) {
    final trek = treks[log.trekId]!;
    expect(may(log.userId, Permission.trackTreks), isTrue, reason: log.id);
    expect(log.simulated, isFalse);
    expect(log.viaLive, log.trace.isNotEmpty);
    expect(log.maxAltitudeM, lessThanOrEqualTo(trek.high.altitudeM + 60), reason: log.id);
    for (var i = 1; i < log.trace.length; i++) {
      expect(log.trace[i].km, greaterThanOrEqualTo(log.trace[i - 1].km), reason: log.id);
      expect(log.trace[i].t, greaterThan(log.trace[i - 1].t), reason: log.id);
    }
  }
  // With only one trek there is, she has just booked it and not been anywhere.
  if (catalog.length > 1) {
    expect(world.logs.where((log) => log.userId == DemoAccounts.member && log.viaLive), isNotEmpty);
  }

  // Shared bills
  final people = [for (final person in hers.people) person.id];
  for (final expense in world.expenses) {
    expect(expense.groupId, hers.id);
    expect(people, containsAll({expense.paidBy, ...expense.among}));
  }
  expect(settle(world.expenses, people), isNotEmpty);
}
