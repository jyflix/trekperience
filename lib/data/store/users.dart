import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'batches.dart';
import 'bookings.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'session.dart';
import 'standing.dart';
import 'world.dart';

final usersProvider = NotifierProvider<UsersNotifier, List<AppUser>>(UsersNotifier.new);

final userByIdProvider = Provider.family<AppUser?, String>((ref, id) {
  for (final user in ref.watch(usersProvider)) {
    if (user.id == id) return user;
  }
  return null;
});

/// Null when signed out.
final currentUserProvider = Provider<AppUser?>((ref) {
  final id = ref.watch(sessionProvider.select((session) => session.userId));
  return id == null ? null : ref.watch(userByIdProvider(id));
});

final roleProvider = Provider<Role>((ref) => ref.watch(currentUserProvider)?.role ?? Role.explorer);

class UsersNotifier extends PersistedList<AppUser> with SeededState {
  @override
  String storeKey() => 'users';

  @override
  List<AppUser> pick(SeedWorld world) => world.users;

  @override
  AppUser readItem(Json json) => AppUser.fromJson(json);

  @override
  Json writeItem(AppUser item) => item.toJson();

  /// Edits your own profile. Role, XP, standing and verified certificates are
  /// not yours to change, so whatever [edit] does to them is undone.
  void updateMe(AppUser Function(AppUser me) edit) {
    final me = guard.requireActive();
    patch(
      me.id,
      (_) => edit(me).copyWith(
        role: me.role,
        xp: me.xp,
        suspended: me.suspended,
        joined: me.joined,
        certifications: me.certifications,
      ),
    );
  }

  /// Turns an Explorer who has finished the four Trail-ready steps into a
  /// Member. Returns whether it did, so the screen knows when to celebrate.
  bool promoteIfTrailReady() {
    final me = guard.requireActive();
    if (me.role != Role.explorer || !TrailReady.of(me).complete) return false;
    patch(me.id, (user) => user.copyWith(role: Role.member));
    award(me.id, Xp.trailReady);
    peek(noticesProvider.notifier).send(
      to: me.id,
      kind: NoticeKind.role,
      title: 'You are Trail-ready',
      body: 'Booking, live tracking and the campfire are open to you now.',
      route: Routes.explore,
    );
    return true;
  }

  void setRole(String userId, Role role) {
    guard.require(Permission.managePeople);
    final user = _other(userId);
    if (user.role == role) return;
    final after = user.copyWith(role: role);
    patch(userId, (_) => after);
    StandingNews(this, user, after).tell();
    peek(noticesProvider.notifier).send(
      to: userId,
      kind: NoticeKind.role,
      title: 'You are now ${_withArticle(role)}',
      body: role.blurb,
      route: Routes.you,
    );
    peek(auditProvider.notifier)
        .record('Changed ${user.name} from ${user.role.label} to ${role.label}');
  }

  /// The [reason] goes to the person and into the audit trail.
  void setSuspended(String userId, bool suspended, {String reason = ''}) {
    guard.require(Permission.managePeople);
    final user = _other(userId);
    if (user.suspended == suspended) return;
    final why = reason.trim();
    final after = user.copyWith(suspended: suspended);
    final today = now;
    final hasTrips = peek(bookingsProvider).any(
      (booking) =>
          booking.userId == userId &&
          booking.status == BookingStatus.confirmed &&
          today.daysUntil(peek(batchByIdProvider(booking.batchId))?.start ?? today) >= 0,
    );
    patch(userId, (_) => after);
    StandingNews(this, user, after).tell();
    peek(noticesProvider.notifier).send(
      to: userId,
      kind: NoticeKind.role,
      title: suspended ? 'Your account is paused' : 'Your account is back',
      body: [
        if (why.isNotEmpty) 'The reason: $why',
        suspended
            ? 'You can look around and send an SOS, nothing else for now.'
            : 'Everything works again.',
        if (suspended && hasTrips) 'Trips you have booked stay booked, and you can cancel them.',
      ].join('\n'),
      route: Routes.you,
    );
    peek(auditProvider.notifier).record(
      '${suspended ? 'Suspended' : 'Reinstated'} ${user.name}${why.isEmpty ? '' : ': $why'}',
    );
  }

  /// An admin who demotes or suspends themselves could leave nobody able to
  /// undo it.
  AppUser _other(String userId) {
    if (userId == me.id) {
      throw const StoreRefusal(Refusal.invalid, 'Another admin has to change your own account.');
    }
    return peek(userByIdProvider(userId)) ??
        (throw const StoreRefusal(Refusal.notFound, 'That person is no longer here.'));
  }

  // For the store's own use. None of these check permissions: the action that
  // calls them already has.

  void enrol(AppUser user) => state = [...state, user];

  void patch(String userId, AppUser Function(AppUser user) edit) =>
      state = [for (final user in state) user.id == userId ? edit(user) : user];

  /// Adds [xp], or takes it back when negative. Never goes below zero.
  void award(String userId, int xp) =>
      patch(userId, (user) => user.copyWith(xp: (user.xp + xp).clamp(0, 1 << 30)));
}

String _withArticle(Role role) => switch (role) {
  Role.explorer => 'an Explorer',
  Role.member => 'a Member',
  Role.leader => 'a Trek leader',
  Role.organiser => 'an Organiser',
  Role.admin => 'an Admin',
};
