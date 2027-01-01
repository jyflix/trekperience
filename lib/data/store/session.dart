import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'settings.dart';
import 'users.dart';

final sessionProvider = NotifierProvider<SessionNotifier, Session>(SessionNotifier.new);

class SessionNotifier extends PersistedNotifier<Session> {
  @override
  String storeKey() => 'session';

  @override
  Session seed() => const Session();

  @override
  Session decode(Object json) => Session.fromJson(json as Map<String, Object?>);

  @override
  Object encode(Session value) => value.toJson();

  /// Switches to an account that already exists, such as one of the demo ones.
  void signInAs(String userId) {
    if (peek(userByIdProvider(userId)) == null) {
      throw const StoreRefusal(Refusal.notFound, 'That account is no longer here.');
    }
    state = Session(userId: userId, sawWelcome: true);
  }

  /// Signs in whoever owns [phone], or starts a new Explorer called [name], from
  /// [city].
  AppUser signInWithPhone(String phone, [String? name, String city = '']) {
    final number = normalisePhone(phone);
    if (number == null) {
      throw const StoreRefusal(Refusal.invalid, 'Enter a 10-digit Indian mobile number.');
    }
    final users = peek(usersProvider);
    final known = users.where((user) => normalisePhone(user.phone) == number);
    final user = known.isNotEmpty ? known.first : _welcome(number, name, city);
    signInAs(user.id);
    return user;
  }

  void signOut() => state = Session(sawWelcome: state.sawWelcome);

  void finishWelcome() => state = Session(userId: state.userId, sawWelcome: true);

  AppUser _welcome(String phone, String? name, String city) {
    if (!peek(flagsProvider).newSignups) {
      throw const StoreRefusal(
        Refusal.switchedOff,
        'New sign-ups are paused for now. Please try again later.',
      );
    }
    final given = name?.trim() ?? '';
    final user = AppUser(
      id: ids.next('u'),
      name: given.isEmpty ? 'New trekker' : given,
      phone: phone,
      city: city.trim(),
      joined: now,
    );
    peek(usersProvider.notifier).enrol(user);
    peek(noticesProvider.notifier).send(
      to: user.id,
      kind: NoticeKind.tip,
      title: 'Welcome, ${user.firstName}',
      body: 'Four short steps make you trail-ready. Then you can book.',
      route: Routes.trailReady,
    );
    return user;
  }
}

/// The role each person last saw themselves in on this phone, by their id. Who
/// became something new while somebody else held the phone hears of it when they
/// are back.
final seenRolesProvider = NotifierProvider<SeenRoles, Map<String, Role>>(SeenRoles.new);

class SeenRoles extends PersistedNotifier<Map<String, Role>> {
  @override
  String storeKey() => 'seen-roles';

  @override
  Map<String, Role> seed() => const {};

  @override
  Map<String, Role> decode(Object json) => {
    for (final MapEntry(:key, :value) in (json as Map<String, Object?>).entries)
      key: ?Role.values.where((role) => role.name == value).firstOrNull,
  };

  @override
  Object encode(Map<String, Role> value) => {
    for (final MapEntry(:key, :value) in value.entries) key: value.name,
  };

  /// Notes that the signed-in person knows what they are now. Returns what they
  /// were when they last looked, or null when that is the same, and when they
  /// have never been here before.
  Role? catchUp() {
    final person = me, before = state[person.id];
    if (before == person.role) return null;
    state = {...state, person.id: person.role};
    return before;
  }
}

/// "+91 98765 43210" from however it was typed, or null when it cannot be an
/// Indian mobile number.
String? normalisePhone(String typed) {
  final digits = typed.replaceAll(RegExp(r'\D'), '');
  final number = switch (digits.length) {
    10 => digits,
    11 when digits.startsWith('0') => digits.substring(1),
    12 when digits.startsWith('91') => digits.substring(2),
    _ => '',
  };
  if (!RegExp(r'^[6-9]\d{9}$').hasMatch(number)) return null;
  return '+91 ${number.substring(0, 5)} ${number.substring(5)}';
}
