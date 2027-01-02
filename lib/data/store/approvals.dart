import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// Every request ever made, newest first.
final approvalsProvider = NotifierProvider<ApprovalsNotifier, List<Approval>>(
  ApprovalsNotifier.new,
);

/// Waiting for an admin, the longest waiting first.
final pendingApprovalsProvider = Provider<List<Approval>>(
  (ref) => [
    for (final approval in ref.watch(approvalsProvider))
      if (approval.isPending) approval,
  ]..sort((a, b) => a.submittedAt.compareTo(b.submittedAt)),
);

/// What the signed-in person has asked for, newest first.
final myApprovalsProvider = Provider<List<Approval>>((ref) {
  final me = ref.watch(currentUserProvider);
  return [
    for (final approval in ref.watch(approvalsProvider))
      if (approval.userId == me?.id) approval,
  ];
});

class ApprovalsNotifier extends PersistedList<Approval> with SeededState {
  @override
  String storeKey() => 'approvals';

  @override
  List<Approval> pick(SeedWorld world) => world.approvals;

  @override
  Approval readItem(Json json) => Approval.fromJson(json);

  @override
  Json writeItem(Approval item) => item.toJson();

  /// Asks to become a trek leader or an organiser. [documents] are the names of
  /// the papers they hold; an organiser also gives the [company] they trade as.
  Approval applyForRole({
    required Role role,
    String note = '',
    List<String> documents = const [],
    String? company,
  }) {
    guard.require(Permission.applyForRole);
    final me = this.me;
    final kind = switch (role) {
      Role.leader => ApprovalKind.leaderRole,
      Role.organiser => ApprovalKind.organiserRole,
      _ => throw const StoreRefusal(
        Refusal.invalid,
        'You can apply to be a trek leader or an organiser.',
      ),
    };
    if (me.role == role) {
      throw StoreRefusal(Refusal.clash, 'You already are: ${role.label}.');
    }
    if (role == Role.organiser && (company ?? '').trim().isEmpty) {
      throw const StoreRefusal(Refusal.invalid, 'Add the name you trade under.');
    }
    final waiting = state.any(
      (approval) => approval.isPending && approval.userId == me.id && approval.kind == kind,
    );
    if (waiting) {
      throw const StoreRefusal(Refusal.clash, 'Your last application is still being looked at.');
    }
    return _ask(
      Approval(
        id: ids.next('ap'),
        kind: kind,
        userId: me.id,
        company: company?.trim(),
        note: note.trim(),
        documents: documents,
        submittedAt: now,
      ),
      '${me.name} wants to be ${role.withArticle}',
    );
  }

  /// Sends a trek in for approval. It stays out of sight until an admin says
  /// yes. One that was turned down can be changed and sent in again under the
  /// same id.
  Trek submitTrek(Trek draft, {String note = ''}) {
    guard.require(Permission.submitTreks);
    final me = this.me;
    _check(draft);
    final earlier = peek(trekByIdProvider(draft.id));
    final isRetry = earlier != null && earlier.organiserId == me.id;
    if (isRetry && (earlier.status == TrekStatus.live || earlier.status == TrekStatus.paused)) {
      throw const StoreRefusal(Refusal.tooLate, 'This trek is already listed.');
    }
    final trek = draft.copyWith(
      id: isRetry ? earlier.id : _freeId(draft.name),
      status: TrekStatus.inReview,
      organiserId: me.id,
      rating: 0,
      ratingCount: 0,
    );
    peek(treksProvider.notifier).put(trek);

    final isWaiting = state.any((approval) => approval.isPending && approval.trekId == trek.id);
    if (!isWaiting) {
      _ask(
        Approval(
          id: ids.next('ap'),
          kind: ApprovalKind.trekListing,
          userId: me.id,
          trekId: trek.id,
          note: note.trim(),
          submittedAt: now,
        ),
        '${me.company ?? me.name} wants to list ${trek.name}',
      );
    }
    return trek;
  }

  /// Says yes or no. Yes gives the person their new role, or puts the trek in
  /// front of everyone. Whoever asked is told, with the [reason].
  void decide(String id, bool approved, [String reason = '']) {
    guard.require(Permission.decideApprovals);
    final found = state.where((approval) => approval.id == id);
    if (found.isEmpty) {
      throw const StoreRefusal(Refusal.notFound, 'That request is gone.');
    }
    final approval = found.first;
    if (!approval.isPending) {
      throw const StoreRefusal(Refusal.tooLate, 'Someone has already decided this.');
    }
    if (approved) _checkOutdated(approval);
    state = [
      for (final other in state)
        other.id == id
            ? approval.decided(approved: approved, byId: me.id, at: now, reason: reason.trim())
            : other,
    ];
    final what = switch (approval.kind) {
      ApprovalKind.leaderRole => _decideRole(approval, Role.leader, approved),
      ApprovalKind.organiserRole => _decideRole(approval, Role.organiser, approved),
      ApprovalKind.trekListing => _decideTrek(approval, approved),
    };
    peek(noticesProvider.notifier).send(
      to: approval.userId,
      kind: NoticeKind.role,
      title: what.title,
      body: reason.trim().isEmpty ? what.body : reason.trim(),
      route: what.route,
      isSetback: !approved,
    );
    final name = peek(userByIdProvider(approval.userId))?.name ?? 'Someone';
    peek(auditProvider.notifier).record(
      '${approved ? 'Approved' : 'Turned down'} $name: ${what.subject}'
      '${reason.trim().isEmpty ? '' : '. ${asSentence(reason)}'}',
    );
  }

  // Small jobs

  /// A role can also be given by hand. Whoever has got one since that nobody
  /// applies from would lose it to their own old application. The one they asked
  /// for cannot be lost, and a yes still brings what stands on the paper.
  void _checkOutdated(Approval approval) {
    final user = peek(userByIdProvider(approval.userId));
    final asked = switch (approval.kind) {
      ApprovalKind.leaderRole => Role.leader,
      ApprovalKind.organiserRole => Role.organiser,
      ApprovalKind.trekListing => null,
    };
    if (user == null || asked == null || user.role == asked) return;
    if (RolePolicy.can(user.role, Permission.applyForRole)) return;
    throw StoreRefusal(
      Refusal.tooLate,
      '${user.firstName} is ${user.role.withArticle} by now, and would lose that. '
      'Turn this down, or change the role on their page.',
    );
  }

  _Outcome _decideRole(Approval approval, Role role, bool approved) {
    if (approved) {
      peek(usersProvider.notifier).patch(
        approval.userId,
        (user) => user.copyWith(
          role: role,
          company: approval.company,
          // The admin has just looked at these papers, so they go on the
          // profile.
          certifications: role == Role.leader
              ? {...user.certifications, ...approval.documents}.toList()
              : null,
        ),
      );
    }
    return (
      subject: role.label,
      title: approved ? 'You are now ${role.withArticle}' : 'Your application was not approved',
      body: approved ? '${role.blurb}.' : 'You can apply again when something has changed.',
      route: approved ? Routes.home : Routes.apply,
    );
  }

  _Outcome _decideTrek(Approval approval, bool approved) {
    final trek = peek(trekByIdProvider(approval.trekId ?? ''));
    if (trek != null) {
      peek(treksProvider.notifier)
          .put(trek.copyWith(status: approved ? TrekStatus.live : TrekStatus.rejected));
    }
    final name = trek?.name ?? 'Your trek';
    return (
      subject: name,
      title: approved ? '$name is live' : '$name was not approved',
      body: approved
          ? 'Trekkers can see it now. Open a batch to take bookings.'
          : 'Change what was asked for and send it in again.',
      route: approved && trek != null ? Routes.trek(trek.id) : Routes.batches,
    );
  }

  Approval _ask(Approval approval, String title) {
    state = [approval, ...state];
    peek(noticesProvider.notifier).send(
      roles: const {Role.admin},
      kind: NoticeKind.role,
      title: title,
      body: approval.note.isEmpty ? 'Waiting for a decision.' : approval.note,
      route: Routes.approvals,
    );
    return approval;
  }

  static void _check(Trek trek) {
    final waypoints = trek.waypoints;
    var runsForward = waypoints.length >= 2 && waypoints.first.km == 0;
    for (var i = 1; i < waypoints.length; i++) {
      runsForward = runsForward && waypoints[i].km > waypoints[i - 1].km;
    }
    final problem = switch (trek) {
      _ when trek.name.trim().isEmpty => 'Give the trek a name.',
      _ when trek.days < 1 => 'A trek takes at least one day.',
      _ when trek.priceFromInr <= 0 => 'Set a starting price.',
      _ when trek.bestMonths.isEmpty => 'Pick the months it is good in.',
      _ when !runsForward =>
        'The route needs a start at 0 km and every point further along than '
            'the one before.',
      _ => null,
    };
    if (problem != null) throw StoreRefusal(Refusal.invalid, problem);
  }

  /// "Rupin Pass" becomes `rupin-pass`, or `rupin-pass-2` when that is taken.
  String _freeId(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final base = slug.isEmpty ? 'trek' : slug;
    final taken = {for (final trek in peek(treksProvider)) trek.id};
    var id = base;
    for (var n = 2; taken.contains(id); n++) {
      id = '$base-$n';
    }
    return id;
  }
}

typedef _Outcome = ({String subject, String title, String body, String route});
