import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// What the button at the foot of a trek does.
enum DockAction {
  manageDates('Manage dates'),
  openPass('Open your pass'),
  chooseDate('Choose a date'),
  getTrailReady('Get trail-ready to book'),
  signIn('Sign in to book'),

  /// No button: [DockPlan.reason] stands in its place.
  none('');

  const DockAction(this.label);

  final String label;
}

/// The one right thing to offer someone on a trek's page, or the reason why
/// there is nothing to offer.
class DockPlan {
  const DockPlan(this.action, {this.priceInr, this.reason = '', this.warning});

  /// [onSale] are the dates still to come with the seats left on each, and
  /// [mine] is this person's own booking on one of them.
  factory DockPlan.of({
    required Trek trek,
    required AppUser? me,
    required bool manages,
    required bool bookingOpen,
    required List<({Batch batch, int seats})> onSale,
    required int month,
    Batch? mine,
  }) {
    final free = [
      for (final (:batch, :seats) in onSale)
        if (seats > 0) batch.priceInr,
    ];
    final price = free.isEmpty ? trek.priceFromInr : free.reduce((a, b) => a < b ? a : b);

    if (manages) {
      return DockPlan(
        DockAction.manageDates,
        priceInr: price,
        reason: onSale.isEmpty ? 'No dates on sale' : Format.plural(onSale.length, 'date'),
      );
    }
    // First of all, or taking a trek off sale looks as if their seat had gone.
    if (mine != null) {
      return DockPlan(
        DockAction.openPass,
        reason: Format.range(mine.start, mine.end),
        warning: switch (trek) {
          Trek(isClosed: true) =>
            'This trek is closed for now. Your booking is still there. Ask your organiser before '
                'you travel.',
          Trek(access: Access.restricted) =>
            'The trail is restricted for now. Ask your organiser before you travel.',
          Trek(status: TrekStatus.live) => null,
          _ => 'No longer on sale. Your booking stays as it is.',
        },
      );
    }
    if (trek.isClosed) {
      return const DockPlan(
        DockAction.none,
        reason: 'This trek is closed for now, so nothing is on sale.',
      );
    }
    if (trek.status != TrekStatus.live) {
      return DockPlan(
        DockAction.none,
        reason: switch (trek.status) {
          TrekStatus.inReview => 'Still being checked, so nothing is on sale yet.',
          TrekStatus.rejected => 'Not approved, so it cannot be booked.',
          TrekStatus.paused || TrekStatus.live => 'Not on sale at the moment.',
        },
      );
    }
    if (me != null && me.suspended) {
      return DockPlan(DockAction.none, priceInr: price, reason: 'Your account is paused.');
    }
    if (!bookingOpen) {
      return DockPlan(
        DockAction.none,
        priceInr: price,
        reason: 'Booking is paused for everyone just now.',
      );
    }
    if (free.isEmpty) {
      return DockPlan(DockAction.none, priceInr: price, reason: _whyEmpty(trek, onSale, month));
    }
    if (me == null) return DockPlan(DockAction.signIn, priceInr: price);
    if (RolePolicy.can(me.role, Permission.bookTreks)) {
      return DockPlan(DockAction.chooseDate, priceInr: price);
    }
    if (me.role == Role.explorer) return DockPlan(DockAction.getTrailReady, priceInr: price);
    return DockPlan(
      DockAction.none,
      priceInr: price,
      reason: 'Members and trek leaders can book this.',
    );
  }

  final DockAction action;

  /// Per person. Null when nothing can be sold.
  final int? priceInr;

  /// Instead of a button, or a few words beside it.
  final String reason;

  /// Something to know before pressing it.
  final String? warning;

  static String _whyEmpty(Trek trek, List<Object> onSale, int month) {
    if (onSale.isNotEmpty) return 'Every date is full right now.';
    if (trek.access == Access.restricted) {
      return 'Nothing is on sale while the trail is restricted.';
    }
    return noDates(trek, month);
  }
}

/// Why there are no dates, and when to look again.
String noDates(Trek trek, int month) {
  if (trek.isInSeason(month)) return 'No dates on sale just now.';
  return switch (nextSeason(trek, month)) {
    final next? => 'No dates yet. The season opens in ${Format.month(next)}.',
    null => 'No dates on sale just now.',
  };
}

/// The next month worth going in, counting from the one after [month].
int? nextSeason(Trek trek, int month) {
  for (var ahead = 1; ahead <= 12; ahead++) {
    final next = (month + ahead - 1) % 12 + 1;
    if (trek.isInSeason(next)) return next;
  }
  return null;
}
