import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  // Written out in full on purpose. A change to who may do what should have to
  // be made twice.
  const allowed = {
    Permission.saveTreks: {...Role.values},
    Permission.takeLessons: {...Role.values},
    Permission.raiseSos: {...Role.values},
    Permission.bookTreks: {Role.member, Role.leader},
    Permission.trackTreks: {Role.member, Role.leader},
    Permission.reviewTreks: {Role.member, Role.leader},
    Permission.splitExpenses: {Role.member, Role.leader},
    Permission.postStories: {Role.member, Role.leader, Role.organiser, Role.admin},
    Permission.reportTrail: {Role.member, Role.leader, Role.organiser},
    Permission.applyForRole: {Role.explorer, Role.member, Role.leader},
    Permission.viewRoster: {Role.leader, Role.organiser, Role.admin},
    Permission.checkInTrekkers: {Role.leader},
    Permission.logHealth: {Role.leader},
    Permission.briefBatch: {Role.leader, Role.organiser},
    Permission.handleBatchIncidents: {Role.leader, Role.admin},
    Permission.manageBatches: {Role.organiser},
    Permission.submitTreks: {Role.organiser},
    Permission.assignLeaders: {Role.organiser},
    Permission.manageBookings: {Role.organiser},
    Permission.viewRevenue: {Role.organiser, Role.admin},
    Permission.decideApprovals: {Role.admin},
    Permission.managePeople: {Role.admin},
    Permission.moderate: {Role.admin},
    Permission.runSafetyDesk: {Role.admin},
    Permission.broadcast: {Role.admin},
    Permission.manageFlags: {Role.admin},
    Permission.viewAudit: {Role.admin},
  };

  test('covers every permission', () {
    expect(allowed.keys, unorderedEquals(Permission.values));
  });

  for (final MapEntry(key: permission, value: roles) in allowed.entries) {
    test('${permission.name} is for ${roles.map((role) => role.name).join(', ')}', () {
      expect({
        for (final role in Role.values)
          if (RolePolicy.can(role, permission)) role,
      }, roles);
    });
  }
}
