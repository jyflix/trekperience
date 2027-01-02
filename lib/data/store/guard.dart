import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'users.dart';

/// Answers what the person holding the phone may do. Every mutation in the
/// store asks it first; screens may watch it to decide what to show.
final guardProvider = Provider<Guard>((ref) => Guard(ref.watch(currentUserProvider)));

class Guard {
  const Guard(this.user);

  /// Null when nobody is signed in.
  final AppUser? user;

  Role get role => user?.role ?? Role.explorer;

  /// A suspended account keeps exactly one right: calling for help.
  bool can(Permission permission) => user?.suspended ?? false
      ? permission == Permission.raiseSos
      : RolePolicy.can(role, permission);

  /// Throws [PermissionDenied] when the role lacks [permission]. A suspended
  /// account is told about that instead: its role is not what is in the way.
  void require(Permission permission) {
    if (can(permission)) return;
    if (user?.suspended ?? false) throw _paused;
    throw PermissionDenied(role, permission);
  }

  AppUser requireUser() =>
      user ?? (throw const StoreRefusal(Refusal.signedOut, 'Sign in to do that.'));

  /// For things any account may do as long as it is in good standing, such as
  /// editing your own profile. Returns the account.
  AppUser requireActive() {
    final user = requireUser();
    if (user.suspended) throw _paused;
    return user;
  }

  static const _paused = StoreRefusal(
    Refusal.suspended,
    'Your account is paused. You can still send an SOS.',
  );
}

enum Refusal {
  signedOut,
  suspended,

  /// The admin has switched this off for now.
  switchedOff,

  /// The authorities have shut the trek.
  trekClosed,

  /// The thing is gone, or never was.
  notFound,

  /// It belongs to someone else.
  notYours,
  soldOut,

  /// Right person, wrong moment: cancelling a finished trek, deciding twice.
  tooLate,

  /// A price or a refund is no longer what they have just read.
  changed,

  /// It clashes with something that is already there.
  clash,

  /// What was filled in does not work.
  invalid,
}

/// Thrown by the store when the role is fine but the rules say no.
///
/// [message] is written for the person who tapped the button: show it as is.
class StoreRefusal implements Exception {
  const StoreRefusal(this.reason, this.message);

  StoreRefusal.trekClosed(Trek trek)
    : this(Refusal.trekClosed, '${trek.name} is closed to trekkers right now.');

  final Refusal reason;
  final String message;

  @override
  String toString() => message;
}
