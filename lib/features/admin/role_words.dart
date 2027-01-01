import '../../domain/domain.dart';

/// Roles and what they open, in words an admin can weigh up.
extension RoleWords on Role {
  /// "a trek leader", "an organiser".
  String get withArticle => switch (this) {
    Role.explorer => 'an explorer',
    Role.member => 'a member',
    Role.leader => 'a trek leader',
    Role.organiser => 'an organiser',
    Role.admin => 'an admin',
  };

  /// "Trek leaders", for a group.
  String get plural => switch (this) {
    Role.explorer => 'Explorers',
    Role.member => 'Members',
    Role.leader => 'Trek leaders',
    Role.organiser => 'Organisers',
    Role.admin => 'Admins',
  };
}

/// What somebody can do after a change that they could not do before, and the
/// other way round.
///
/// Worked out from [RolePolicy], so this can never promise something the store
/// will refuse.
({List<String> gains, List<String> losses}) roleChange(Role from, Role to) {
  final before = RolePolicy.grants[from]!, after = RolePolicy.grants[to]!;
  List<String> say(Set<Permission> permissions) => [
    for (final permission in Permission.values)
      if (permissions.contains(permission)) ?_words[permission],
  ];
  return (gains: say(after.difference(before)), losses: say(before.difference(after)));
}

/// The ones worth a line. Applying for a role says nothing to an admin.
const _words = {
  Permission.bookTreks: 'Book seats',
  Permission.trackTreks: 'Record walks',
  Permission.postStories: 'Post at the campfire',
  Permission.reviewTreks: 'Review treks',
  Permission.reportTrail: 'Report trail conditions',
  Permission.splitExpenses: 'Split costs with a group',
  Permission.viewRoster: 'See who is on their batches',
  Permission.checkInTrekkers: 'Check people in',
  Permission.logHealth: 'Log health rounds',
  Permission.briefBatch: 'Brief a batch',
  Permission.handleBatchIncidents: 'Answer incidents',
  Permission.manageBatches: 'Open and price batches',
  Permission.submitTreks: 'List treks of their own',
  Permission.assignLeaders: 'Put leaders in charge',
  Permission.manageBookings: 'Handle bookings',
  Permission.viewRevenue: 'See takings',
  Permission.decideApprovals: 'Decide approvals',
  Permission.managePeople: 'Change roles and suspend people',
  Permission.moderate: 'Take posts down',
  Permission.runSafetyDesk: 'Run the safety desk',
  Permission.broadcast: 'Write to everyone',
  Permission.manageFlags: 'Open and close parts of the app',
  Permission.viewAudit: 'Read the record',
};
