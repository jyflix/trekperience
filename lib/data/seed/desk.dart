import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'batches.dart';
import 'moments.dart';
import 'people.dart';

/// What is waiting for Kabir, and what he has already decided. Newest first.
List<Approval> seedApprovals(Moments when, List<Trek> drafts) => [
  Approval(
    id: 'ap-nikhil',
    kind: ApprovalKind.leaderRole,
    userId: Cast.nikhil,
    note:
        'Four seasons as a helper in Garhwal, two of them with Bikram. I would '
        'like to start with easy treks.',
    documents: const ['Basic Mountaineering Course (BMC)', 'Wilderness First Aid (WFA)'],
    submittedAt: when.at(0, 7, 45),
  ),
  for (final (index, draft) in drafts.indexed)
    Approval(
      id: 'ap-${draft.id}',
      kind: ApprovalKind.trekListing,
      userId: draft.organiserId!,
      trekId: draft.id,
      note: index == 0
          ? 'Walked it twice last season with groups of eight. Water points and '
                'camps are checked.'
          : 'People keep asking for a shaded walk near Pune.',
      submittedAt: when.at(1 + 2 * index, 15, 20),
    ),
  Approval(
    id: 'ap-prabin',
    kind: ApprovalKind.organiserRole,
    userId: Cast.prabin,
    company: 'Teesta Bend Expeditions',
    note:
        'We have taken small groups up to Sandakphu and into West Sikkim since '
        '2019 and would like to list our batches here.',
    documents: const ['GST registration', 'State tourism registration', 'Group accident insurance'],
    submittedAt: when.at(2, 11, 5),
  ),
  Approval(
    id: 'ap-lalrin',
    kind: ApprovalKind.leaderRole,
    userId: Cast.lalrin,
    note: 'I take our college club out every month in Mizoram and Meghalaya.',
    documents: const ['Basic Mountaineering Course (BMC)'],
    submittedAt: when.at(4, 18, 30),
  ),
  Approval(
    id: 'ap-sayali',
    kind: ApprovalKind.leaderRole,
    userId: Cast.sayali,
    documents: const ['Basic Mountaineering Course (BMC)'],
    submittedAt: when.at(64, 10, 15),
  ).decided(approved: true, byId: DemoAccounts.admin, at: when.at(62, 12, 40)),
  Approval(
    id: 'ap-lucky',
    kind: ApprovalKind.organiserRole,
    userId: Cast.lucky,
    company: 'Lucky Permit Services',
    submittedAt: when.at(41, 21, 10),
  ).decided(
    approved: false,
    byId: DemoAccounts.admin,
    at: when.at(40, 9, 35),
    reason: 'Permits are issued by the forest department only. Nobody may sell them on.',
  ),
]..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

/// The banner for this time of year.
Announcement seedAnnouncement(Moments when) {
  final (level, title, body) = switch (Ritu.of(when.now.month)) {
    Ritu.shishir => (
      AdvisoryLevel.advisory,
      'Snow on the high trails',
      'Expect snow and black ice above 2,800 m in Uttarakhand, Himachal and '
          'Kashmir. Carry microspikes and check for avalanche warnings.',
    ),
    Ritu.vasant => (
      AdvisoryLevel.advisory,
      'The forests are dry',
      'Fire season has begun in Uttarakhand and Himachal. No campfires, and '
          'carry every cigarette end back with you.',
    ),
    Ritu.grishma => (
      AdvisoryLevel.advisory,
      'Storms build after noon',
      'Before the monsoon most afternoons turn stormy. Be over the pass by '
          'eleven and off open ridges by one.',
    ),
    Ritu.varsha => (
      AdvisoryLevel.alert,
      'Landslide season on hill roads',
      'Check the road before you travel in Uttarakhand, Himachal and Sikkim. '
          'Keep a spare day each way.',
    ),
    Ritu.sharad => (
      AdvisoryLevel.info,
      'Clear days, cold nights',
      'Nights above 3,500 m are below freezing already. Pack one layer more '
          'than you think you need.',
    ),
    Ritu.hemant => (
      AdvisoryLevel.info,
      'Short days',
      'It is dark by half past five in the hills. Plan to be in camp by three.',
    ),
  };
  return Announcement(
    id: 'an-season',
    level: level,
    title: title,
    body: body,
    at: when.at(2, 9, 15),
    byName: 'Kabir Menon',
    isSample: true,
  );
}

/// When Meera gave Stanzin the next batch.
DateTime assignedAt(Moments when) => when.at(1, 11, 25);

/// What the people who run things have been up to. Newest first.
List<AuditEntry> seedAudit(
  Moments when,
  SeedBatches batches,
  List<Trek> treks,
  List<AppUser> users,
  List<Approval> approvals,
  Announcement announcement,
) {
  const kabir = DemoAccounts.admin, meera = DemoAccounts.organiser;
  final names = {for (final trek in treks) trek.id: trek.name};
  final byId = {for (final user in users) user.id: user};
  String label(Batch batch) => '${names[batch.trekId]}, ${shortDate(batch.start)}';

  final lines = [
    (assignedAt(when), meera, 'Put Stanzin Dolma in charge of ${label(batches.next)}'),
    (announcement.at, kabir, 'Published “${announcement.title}”'),
    (when.at(9, 10, 12), kabir, 'Took down a post by Pankaj Mehra: Selling something, or a scam'),
    (when.at(9, 10, 20), kabir, 'Suspended Pankaj Mehra'),
    (when.at(12, 16, 50), meera, 'Put Stanzin Dolma in charge of ${label(batches.onTrail)}'),
    (when.at(26, 15, 0), kabir, 'Turned SOS drills on'),
    (when.at(26, 17, 30), kabir, 'Turned SOS drills off'),
    for (final approval in approvals)
      if (approval.decidedAt case final at?)
        (
          at,
          kabir,
          '${approval.decision == Decision.approved ? 'Approved' : 'Turned down'} '
              '${byId[approval.userId]!.name}: ${approval.kind.label}'
              '${approval.reason.isEmpty ? '' : '. ${approval.reason}'}',
        ),
  ]..sort((a, b) => b.$1.compareTo(a.$1));
  return [
    for (final (index, (at, actorId, text)) in lines.indexed)
      AuditEntry(
        id: 'au-${index + 1}',
        at: at,
        actorId: actorId,
        actorName: byId[actorId]!.name,
        actorRole: byId[actorId]!.role,
        text: text,
      ),
  ];
}
