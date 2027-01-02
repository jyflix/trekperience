import 'package:material_ui/material_ui.dart';

import '../domain/role.dart';
import 'routes.dart';

/// One place in the bottom bar.
class TabSpec {
  const TabSpec(this.path, this.label, this.icon, this.activeIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Five tabs for each role. A tab that two roles share is the same branch, so
/// it keeps its place when someone moves up.
abstract final class Tabs {
  static const home = TabSpec(
    Routes.home,
    'Home',
    Icons.landscape_outlined,
    Icons.landscape_rounded,
  );
  static const explore = TabSpec(
    Routes.explore,
    'Explore',
    Icons.explore_outlined,
    Icons.explore_rounded,
  );
  static const learn = TabSpec(Routes.learn, 'Learn', Icons.school_outlined, Icons.school_rounded);
  static const trail = TabSpec(Routes.trail, 'Trail', Icons.hiking_outlined, Icons.hiking_rounded);
  static const campfire = TabSpec(
    Routes.campfire,
    'Campfire',
    Icons.local_fire_department_outlined,
    Icons.local_fire_department_rounded,
  );
  static const you = TabSpec(Routes.you, 'You', Icons.person_outline_rounded, Icons.person_rounded);
  static const roster = TabSpec(
    Routes.roster,
    'Roster',
    Icons.groups_outlined,
    Icons.groups_rounded,
  );
  static const field = TabSpec(Routes.field, 'Field', Icons.flag_outlined, Icons.flag_rounded);
  static const incidents = TabSpec(
    Routes.incidents,
    'Incidents',
    Icons.emergency_outlined,
    Icons.emergency_rounded,
  );
  static const batches = TabSpec(
    Routes.batches,
    'Batches',
    Icons.calendar_month_outlined,
    Icons.calendar_month_rounded,
  );
  static const desk = TabSpec(
    Routes.desk,
    'Bookings',
    Icons.confirmation_number_outlined,
    Icons.confirmation_number_rounded,
  );
  static const catalogue = TabSpec(
    Routes.catalogue,
    'Treks',
    Icons.map_outlined,
    Icons.map_rounded,
  );
  static const approvals = TabSpec(
    Routes.approvals,
    'Approvals',
    Icons.fact_check_outlined,
    Icons.fact_check_rounded,
  );
  static const safety = TabSpec(
    Routes.safety,
    'Safety',
    Icons.health_and_safety_outlined,
    Icons.health_and_safety_rounded,
  );
  static const people = TabSpec(
    Routes.people,
    'People',
    Icons.groups_outlined,
    Icons.groups_rounded,
  );

  /// Every branch of the shell, in a fixed order.
  static const all = [
    home,
    explore,
    learn,
    trail,
    campfire,
    you,
    roster,
    field,
    incidents,
    batches,
    desk,
    catalogue,
    approvals,
    safety,
    people,
  ];

  /// Tabs that roles without them can still open, as a page with a way back: a
  /// leader finds a trek, a member repeats a lesson.
  static const openToVisit = [Routes.explore, Routes.learn, Routes.trail, Routes.campfire];

  static const Map<Role, List<TabSpec>> _byRole = {
    Role.explorer: [home, explore, learn, campfire, you],
    Role.member: [home, explore, trail, campfire, you],
    Role.leader: [home, roster, field, incidents, you],
    Role.organiser: [home, batches, desk, catalogue, you],
    Role.admin: [home, approvals, safety, people, you],
  };

  static List<TabSpec> of(Role role) => _byRole[role]!;
}
