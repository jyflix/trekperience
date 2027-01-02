/// Who someone is in the app, and what that lets them do.
///
/// Screens ask [RolePolicy] before showing an action and the store asks it
/// again before performing one, so hiding a button is never the only guard.
library;

enum Role {
  /// New here. Can look at everything, try the quiz and learn.
  explorer,

  /// Trail-ready: emergency contact, health note and ID are on file.
  member,

  /// Walks at the front. Runs a batch on the mountain.
  leader,

  /// Runs the trekking company: treks, batches, bookings, leaders.
  organiser,

  /// Runs the platform: approvals, safety desk, people, controls.
  admin;

  String get label => switch (this) {
    explorer => 'Explorer',
    member => 'Member',
    leader => 'Trek leader',
    organiser => 'Organiser',
    admin => 'Admin',
  };

  /// "a trek leader", "an organiser".
  String get withArticle => switch (this) {
    Role.explorer => 'an explorer',
    Role.member => 'a member',
    Role.leader => 'a trek leader',
    Role.organiser => 'an organiser',
    Role.admin => 'an admin',
  };

  String get blurb => switch (this) {
    explorer => 'Look around, take the quiz, learn the basics',
    member => 'Book, track, share and collect milestones',
    leader => 'Roster, health rounds, headcounts, incidents',
    organiser => 'Treks, batches, bookings and leaders',
    admin => 'Approvals, safety desk, people and controls',
  };
}

enum Permission {
  // Anyone with an account
  saveTreks,
  takeLessons,
  raiseSos,

  // Members
  bookTreks,
  trackTreks,
  postStories,
  reviewTreks,
  reportTrail,
  splitExpenses,
  applyForRole,

  // Leaders
  viewRoster,
  checkInTrekkers,
  logHealth,
  briefBatch,
  handleBatchIncidents,

  // Organisers
  manageBatches,
  submitTreks,
  assignLeaders,
  manageBookings,
  viewRevenue,

  // Admins
  decideApprovals,
  managePeople,
  moderate,
  runSafetyDesk,
  broadcast,
  manageFlags,
  viewAudit,
}

abstract final class RolePolicy {
  static const _everyone = {Permission.saveTreks, Permission.takeLessons, Permission.raiseSos};

  static const _walks = {
    ..._everyone,
    Permission.bookTreks,
    Permission.trackTreks,
    Permission.postStories,
    Permission.reviewTreks,
    Permission.reportTrail,
    Permission.splitExpenses,
    Permission.applyForRole,
  };

  static const Map<Role, Set<Permission>> grants = {
    Role.explorer: {..._everyone, Permission.applyForRole},
    Role.member: _walks,
    Role.leader: {
      ..._walks,
      Permission.viewRoster,
      Permission.checkInTrekkers,
      Permission.logHealth,
      Permission.briefBatch,
      Permission.handleBatchIncidents,
    },
    Role.organiser: {
      ..._everyone,
      Permission.postStories,
      Permission.reportTrail,
      Permission.viewRoster,
      Permission.briefBatch,
      Permission.manageBatches,
      Permission.submitTreks,
      Permission.assignLeaders,
      Permission.manageBookings,
      Permission.viewRevenue,
    },
    Role.admin: {
      ..._everyone,
      Permission.postStories,
      Permission.viewRoster,
      Permission.handleBatchIncidents,
      Permission.viewRevenue,
      Permission.decideApprovals,
      Permission.managePeople,
      Permission.moderate,
      Permission.runSafetyDesk,
      Permission.broadcast,
      Permission.manageFlags,
      Permission.viewAudit,
    },
  };

  static bool can(Role role, Permission permission) => grants[role]!.contains(permission);
}

/// Thrown by the store when someone attempts an action their role lacks.
class PermissionDenied implements Exception {
  const PermissionDenied(this.role, this.permission);

  final Role role;
  final Permission permission;

  @override
  String toString() => '${role.label} cannot ${permission.name}';
}
