import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'batches.dart';
import 'incidents.dart';
import 'moments.dart';
import 'people.dart';
import 'post_lines.dart';
import 'rooms.dart';

/// What each demo account finds in its notification list. Every line leads to
/// something that is really there. Newest first.
List<Notice> seedNotices(
  Moments when, {
  required SeedBatches batches,
  required List<Booking> bookings,
  required List<Trek> treks,
  required List<Trek> drafts,
  required List<TrekLog> logs,
  required Announcement announcement,
}) {
  final names = {for (final trek in treks) trek.id: trek.name};
  final next = batches.next;
  final nextTrek = names[next.trekId]!;
  final nextLabel = '$nextTrek, ${shortDate(next.start)}';
  final daysToGo = when.today.daysUntil(next.start);
  Booking ananyasOn(bool Function(Booking) test) =>
      bookings.firstWhere((booking) => booking.userId == DemoAccounts.member && test(booking));
  final hers = ananyasOn((booking) => booking.batchId == next.id);
  final cancelled = bookings.where(
    (booking) => booking.userId == DemoAccounts.member && booking.isCancelled,
  );
  final stamped = logs.where((log) => log.userId == DemoAccounts.member);
  final unled = batches.ahead.where(
    (batch) => batch.organiserId == DemoAccounts.organiser && batch.leaderId == null,
  );
  final pen = _Pen();

  pen
    // Ishaan
    ..to(
      DemoAccounts.explorer,
      NoticeKind.tip,
      when.ago(minutes: 38),
      'Welcome, Ishaan',
      'Four short steps make you Trail-ready. Then you can book.',
      Routes.trailReady,
    )
    ..to(
      DemoAccounts.explorer,
      NoticeKind.tip,
      when.ago(minutes: 37),
      'Not sure where to start?',
      'Answer a few questions and we will find you a good first trek.',
      Routes.match,
    )
    // Ananya
    ..to(
      DemoAccounts.member,
      NoticeKind.tip,
      when.at(0, 8),
      '${counted(daysToGo, 'day')} to go',
      'Time to start packing for $nextTrek.',
      Routes.packing(next.trekId),
    )
    ..to(
      DemoAccounts.member,
      NoticeKind.community,
      when.ago(hours: 2, minutes: 20),
      'Bikram replied to you',
      'Next time read the list. I wrote half of it for people like you two.',
      Routes.post(ananyasPostId),
    )
    ..to(
      DemoAccounts.member,
      NoticeKind.batch,
      when.at(1, 20, 20),
      '$nextTrek: a note from Stanzin',
      pinnedNote,
      Routes.room(next.id),
    )
    ..to(
      DemoAccounts.member,
      NoticeKind.booking,
      hers.createdAt,
      'You are going to $nextTrek',
      '${counted(hers.heads, 'seat')} for ${shortDate(next.start)}. Your pass '
          'is ${hers.code}.',
      Routes.pass(hers.id),
      isRead: true,
    );
  if (cancelled.isNotEmpty) {
    final booking = cancelled.first;
    pen.to(
      DemoAccounts.member,
      NoticeKind.booking,
      booking.cancelledAt!,
      'Booking cancelled: ${names[booking.trekId]}',
      '${rupees(booking.refundInr ?? 0)} is on its way back to your '
          '${booking.paidWith}.',
      Routes.pass(booking.id),
      isRead: true,
    );
  }
  if (stamped.isNotEmpty) {
    final log = stamped.first;
    final days = treks.firstWhere((trek) => trek.id == log.trekId).days;
    pen.to(
      DemoAccounts.member,
      NoticeKind.community,
      log.startedAt.plusDays(days).add(const Duration(hours: 19)),
      '${names[log.trekId]} is in your passport',
      'Stamped. Add your notes and photos while you remember them.',
      Routes.journalEntry(log.id),
      isRead: true,
    );
  }

  pen
    // Stanzin
    ..to(
      DemoAccounts.leader,
      NoticeKind.batch,
      when.at(0, 5, 10),
      'Four people are not checked in yet',
      'They came up with the second vehicle. Scan their passes when you meet '
          'them.',
      Routes.roster,
    )
    ..to(
      DemoAccounts.leader,
      NoticeKind.batch,
      when.ago(hours: 30),
      'You are leading $nextLabel',
      'Meet at ${next.meetingPoint}, ${next.reportAt}.',
      Routes.roster,
      isRead: true,
    )
    ..to(
      DemoAccounts.leader,
      NoticeKind.booking,
      hers.createdAt,
      'Ananya is joining $nextLabel',
      '${counted(hers.heads, 'seat')} added to your roster.',
      Routes.roster,
      isRead: true,
    )
    // Meera
    ..to(
      DemoAccounts.organiser,
      NoticeKind.booking,
      hers.createdAt,
      '${counted(hers.heads, 'seat')} booked on $nextLabel',
      'Ananya Deshmukh paid ${rupees(hers.fare.total)} by ${hers.paidWith}.',
      Routes.editBatch(next.id),
      isRead: true,
    );
  for (final booking in bookings.where((booking) => booking.batchId == next.id).take(2)) {
    pen.to(
      DemoAccounts.organiser,
      NoticeKind.booking,
      booking.createdAt,
      '${counted(booking.heads, 'seat')} booked on $nextLabel',
      '${booking.leadName} paid ${rupees(booking.fare.total)} by '
          '${booking.paidWith}.',
      Routes.editBatch(next.id),
    );
  }
  if (unled.isNotEmpty) {
    final batch = unled.first;
    pen.to(
      DemoAccounts.organiser,
      NoticeKind.batch,
      when.at(0, 7),
      'No leader yet for ${names[batch.trekId]}',
      'It leaves on ${shortDate(batch.start)}. See who is free.',
      Routes.assign,
    );
  }
  pen
    ..to(
      DemoAccounts.organiser,
      NoticeKind.role,
      when.ago(hours: 20, minutes: 30),
      '${drafts.firstOrNull?.name ?? 'Your trek'} is being looked at',
      'An admin checks the route and the permits. You will hear from us.',
      Routes.batches,
      isRead: true,
    )
    // The safety notices, as the store would have sent them
    ..to(
      DemoAccounts.organiser,
      NoticeKind.safety,
      when.at(0, 8, 30),
      'Stanzin reported someone unwell',
      '${names[batches.onTrail.trekId]}. Open it for details.',
      Routes.incident(batchIncidentId),
    )
    ..toRole(
      Role.admin,
      NoticeKind.safety,
      when.at(0, 8, 30),
      'Stanzin Dolma reported someone unwell',
      '${names[batches.onTrail.trekId]}. Open it for details.',
      Routes.incident(batchIncidentId),
      readBy: const {DemoAccounts.admin},
    )
    ..toRole(
      Role.admin,
      NoticeKind.safety,
      when.ago(minutes: 26),
      'SOS: Yash Agarwal',
      'Nobody has answered yet. Open it to respond.',
      Routes.incident(sosIncidentId),
    )
    ..toRole(
      Role.admin,
      NoticeKind.role,
      when.ago(hours: 7),
      'Nikhil Rawat wants to be a trek leader',
      'Two certificates attached.',
      Routes.approvals,
    )
    ..toRole(
      Role.admin,
      NoticeKind.community,
      when.ago(hours: 25),
      'A post was reported',
      'Selling fake permits',
      Routes.moderation,
    )
    ..toRole(
      Role.admin,
      NoticeKind.role,
      when.ago(days: 2, hours: 5),
      'Prabin Gurung wants to be an organiser',
      'Three documents attached.',
      Routes.approvals,
      readBy: const {DemoAccounts.admin},
    );
  pen.notices.add(
    Notice(
      id: 'nt-season',
      roles: Role.values.toSet(),
      kind: NoticeKind.safety,
      title: announcement.title,
      body: announcement.body,
      at: announcement.at,
      route: Routes.home,
      readBy: const {
        DemoAccounts.member,
        DemoAccounts.leader,
        DemoAccounts.organiser,
        DemoAccounts.admin,
      },
    ),
  );
  return pen.notices..sort((a, b) => b.at.compareTo(a.at));
}

class _Pen {
  final notices = <Notice>[];

  void to(
    String userId,
    NoticeKind kind,
    DateTime at,
    String title,
    String body,
    String route, {
    bool isRead = false,
  }) => notices.add(
    Notice(
      id: 'nt-${notices.length + 1}',
      userId: userId,
      kind: kind,
      title: title,
      body: body,
      at: at,
      route: route,
      readBy: isRead ? {userId} : const {},
    ),
  );

  void toRole(
    Role role,
    NoticeKind kind,
    DateTime at,
    String title,
    String body,
    String route, {
    Set<String> readBy = const {},
  }) => notices.add(
    Notice(
      id: 'nt-${notices.length + 1}',
      roles: {role},
      kind: kind,
      title: title,
      body: body,
      at: at,
      route: route,
      readBy: readBy,
    ),
  );
}
