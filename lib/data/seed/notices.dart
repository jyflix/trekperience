import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'batches.dart';
import 'desk.dart';
import 'moments.dart';
import 'people.dart';
import 'post_lines.dart';
import 'rooms.dart';

/// What each demo account finds in its notification list, newest first.
///
/// Every line is about something that is really there, and takes its time and
/// its words from it: a notice that leads nowhere is worse than none.
List<Notice> seedNotices(
  Moments when, {
  required SeedBatches batches,
  required List<Booking> bookings,
  required List<Post> posts,
  required List<Incident> incidents,
  required List<Approval> approvals,
  required List<TrekLog> logs,
  required List<Trek> treks,
  required List<Trek> drafts,
  required List<AppUser> users,
  required Announcement announcement,
}) {
  final pen = _Pen();
  final trekOf = {
    for (final trek in [...treks, ...drafts]) trek.id: trek,
  };
  final userOf = {for (final user in users) user.id: user};
  _ishaans(pen, when);
  _ananyas(pen, when, batches.next, bookings, posts, logs, trekOf);
  _stanzins(pen, when, batches, bookings, trekOf);
  _meeras(pen, when, batches, bookings, approvals, trekOf);
  _kabirs(pen, posts, approvals, trekOf, userOf);
  _emergencies(pen, batches, incidents, trekOf);
  pen.add(
    NoticeKind.safety,
    announcement.at,
    announcement.title,
    'Sample notice. ${announcement.body}',
    Routes.home,
    roles: Role.values.toSet(),
    readBy: const {
      DemoAccounts.member,
      DemoAccounts.leader,
      DemoAccounts.organiser,
      DemoAccounts.admin,
    },
  );
  return pen.notices..sort((a, b) => b.at.compareTo(a.at));
}

void _ishaans(_Pen pen, Moments when) => pen
  ..add(
    NoticeKind.tip,
    when.ago(minutes: 38),
    'Welcome, Ishaan',
    'Four short steps make you trail-ready. Then you can book.',
    Routes.trailReady,
    to: DemoAccounts.explorer,
  )
  ..add(
    NoticeKind.tip,
    when.ago(minutes: 37),
    'Not sure where to start?',
    'Answer a few questions and we will find you a good first trek.',
    Routes.match,
    to: DemoAccounts.explorer,
  );

void _ananyas(
  _Pen pen,
  Moments when,
  Batch next,
  List<Booking> bookings,
  List<Post> posts,
  List<TrekLog> logs,
  Map<String, Trek> trekOf,
) {
  const her = DemoAccounts.member;
  final trek = trekOf[next.trekId]!.name;
  final hers = [
    for (final booking in bookings)
      if (booking.userId == her) booking,
  ];
  final booking = hers.firstWhere((booking) => booking.batchId == next.id);
  final reply = posts.firstWhere((post) => post.id == ananyasPostId).comments.last;
  pen
    ..add(
      NoticeKind.tip,
      when.at(0, 8),
      '${counted(when.today.daysUntil(next.start), 'day')} to go',
      'Time to start packing for $trek.',
      Routes.packing(next.trekId),
      to: her,
    )
    ..add(
      NoticeKind.community,
      reply.at,
      'Bikram replied to you',
      reply.text,
      Routes.post(ananyasPostId),
      to: her,
    )
    ..add(
      NoticeKind.batch,
      pinnedNoteAt(when),
      '$trek: a note from Stanzin',
      pinnedNote,
      Routes.room(next.id),
      to: her,
    )
    ..add(
      NoticeKind.booking,
      booking.createdAt,
      'You are going to $trek',
      '${counted(booking.heads, 'seat')} for ${shortDate(next.start)}. Your pass '
          'is ${booking.code}.',
      Routes.pass(booking.id),
      to: her,
      readBy: const {her},
    );
  for (final booking in hers.where((booking) => booking.isCancelled)) {
    pen.add(
      NoticeKind.booking,
      booking.cancelledAt!,
      'Booking cancelled: ${trekOf[booking.trekId]!.name}',
      '${rupees(booking.refundInr!)} is on its way back to your ${booking.paidWith}.',
      Routes.pass(booking.id),
      to: her,
      isSetback: true,
      readBy: const {her},
    );
  }
  final latest = logs.where((log) => log.userId == her).firstOrNull;
  if (latest != null) {
    final trek = trekOf[latest.trekId]!;
    pen.add(
      NoticeKind.community,
      latest.startedAt.plusDays(trek.days - 1).add(const Duration(hours: 19)),
      '${trek.name} is in your passport',
      'Add your notes and photos while you remember them.',
      Routes.journalEntry(latest.id),
      to: her,
      readBy: const {her},
    );
  }
}

void _stanzins(
  _Pen pen,
  Moments when,
  SeedBatches batches,
  List<Booking> bookings,
  Map<String, Trek> trekOf,
) {
  const her = DemoAccounts.leader;
  final next = batches.next;
  final what = '${trekOf[next.trekId]!.name}, ${shortDate(next.start)}';
  final missing = [
    for (final booking in bookings)
      if (booking.batchId == batches.onTrail.id) booking.heads - booking.checkedInIds.length,
  ].fold(0, (sum, count) => sum + count);
  pen
    ..add(
      NoticeKind.batch,
      when.at(0, 5, 10),
      '${counted(missing, 'person is', 'people are')} not checked in yet',
      'They came up with the second vehicle. Scan their passes when you meet them.',
      Routes.roster,
      to: her,
    )
    ..add(
      NoticeKind.batch,
      assignedAt(when),
      'You are leading $what',
      'Meet at ${next.meetingPoint}, ${Format.time(next.reportsAt)}.',
      Routes.roster,
      to: her,
      readBy: const {her},
    );
}

void _meeras(
  _Pen pen,
  Moments when,
  SeedBatches batches,
  List<Booking> bookings,
  List<Approval> approvals,
  Map<String, Trek> trekOf,
) {
  const her = DemoAccounts.organiser;
  final next = batches.next;
  final what = '${trekOf[next.trekId]!.name}, ${shortDate(next.start)}';
  for (final booking in bookings.where((booking) => booking.batchId == next.id)) {
    final isOld = booking.createdAt.daysUntil(when.now) > 7;
    pen.add(
      NoticeKind.booking,
      booking.createdAt,
      '${counted(booking.heads, 'seat')} booked on $what',
      '${booking.leadName} paid ${rupees(booking.fare.total)} by ${booking.paidWith}.',
      Routes.editBatch(next.id),
      to: her,
      readBy: isOld ? const {her} : const {},
    );
  }
  final unled = batches.ahead
      .where((batch) => batch.organiserId == her && batch.leaderId == null)
      .firstOrNull;
  if (unled != null) {
    pen.add(
      NoticeKind.batch,
      when.at(0, 7),
      'No leader yet for ${trekOf[unled.trekId]!.name}',
      'It leaves on ${shortDate(unled.start)}. See who is free.',
      Routes.assign,
      to: her,
    );
  }
}

/// Written the way the store writes them when someone sends something in.
void _kabirs(
  _Pen pen,
  List<Post> posts,
  List<Approval> approvals,
  Map<String, Trek> trekOf,
  Map<String, AppUser> userOf,
) {
  const his = DemoAccounts.admin;
  for (final (index, approval) in approvals.where((approval) => approval.isPending).indexed) {
    final AppUser(:name, :company) = userOf[approval.userId]!;
    pen.add(
      NoticeKind.role,
      approval.submittedAt,
      switch (approval.kind) {
        ApprovalKind.leaderRole => '$name wants to be a trek leader',
        ApprovalKind.organiserRole => '$name wants to be an organiser',
        ApprovalKind.trekListing =>
          '${company ?? name} wants to list ${trekOf[approval.trekId]!.name}',
      },
      approval.note,
      Routes.approvals,
      roles: const {Role.admin},
      // He has seen the older ones and not got round to them.
      readBy: index >= 2 ? const {his} : const {},
    );
  }
  final reported = posts.firstWhere((post) => post.id == reportedPostId);
  pen.add(
    NoticeKind.community,
    reported.at.add(const Duration(hours: 3)),
    'A post was reported',
    reported.reports.values.first,
    Routes.moderation,
    roles: const {Role.admin},
  );
}

/// Open incidents, to everyone who can do something about them.
void _emergencies(
  _Pen pen,
  SeedBatches batches,
  List<Incident> incidents,
  Map<String, Trek> trekOf,
) {
  for (final incident in incidents.where((incident) => incident.isOpen)) {
    final title = '${incident.kind.label}: ${incident.who}';
    final body = '${trekOf[incident.trekId]!.name}, at ${metres(incident.altitudeM!)}.';
    final route = Routes.incident(incident.id);
    final isSeen = incident.status != IncidentStatus.raised;
    pen.add(
      NoticeKind.safety,
      incident.createdAt,
      title,
      body,
      route,
      roles: const {Role.admin},
      readBy: isSeen ? const {DemoAccounts.admin} : const {},
    );
    if (incident.batchId == batches.onTrail.id) {
      pen.add(
        NoticeKind.safety,
        incident.createdAt,
        title,
        body,
        route,
        to: batches.onTrail.organiserId,
      );
    }
  }
}

class _Pen {
  final notices = <Notice>[];

  void add(
    NoticeKind kind,
    DateTime at,
    String title,
    String body,
    String route, {
    String? to,
    Set<Role>? roles,
    bool isSetback = false,
    Set<String> readBy = const {},
  }) => notices.add(
    Notice(
      id: 'nt-${notices.length + 1}',
      userId: to,
      roles: roles,
      kind: kind,
      title: title,
      body: body,
      at: at,
      route: route,
      isSetback: isSetback,
      readBy: readBy,
    ),
  );
}
