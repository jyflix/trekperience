import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/guard.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';

import '../domain/sample.dart';

export 'package:trekperience/data/seed/people.dart' show DemoAccounts;
export 'package:trekperience/data/store/guard.dart';
export 'package:trekperience/domain/domain.dart';

/// The whole store on one phone, with a clock the test can turn.
///
/// The demo world is there, but tests open their own treks, batches and
/// accounts, so they do not care which treks the app ships with.
class Phone {
  Phone({DateTime? at, MemoryJsonStore? storage, this.overrides = const []})
    : now = at ?? DateTime(2026, 5, 15, 10),
      storage = storage ?? MemoryJsonStore() {
    _launch();
  }

  DateTime now;
  final MemoryJsonStore storage;
  final List<Override> overrides;
  late ProviderContainer _app;
  var _joined = 0;

  void _launch() => _app = ProviderContainer.test(
    overrides: [
      jsonStoreProvider.overrideWithValue(storage),
      clockProvider.overrideWithValue(() => now),
      ...overrides,
    ],
  );

  T read<T>(ProviderListenable<T> provider) => _app.read(provider);

  /// Comes back to the front, perhaps on another day than it left.
  void wake() => _app.invalidate(todayProvider);

  /// Closes the app and opens it again.
  Future<void> restart() async {
    await pumpEventQueue();
    _app.dispose();
    _launch();
  }

  /// Hands the phone to someone else. Null signs out.
  void as(String? userId) {
    final session = read(sessionProvider.notifier);
    userId == null ? session.signOut() : session.signInAs(userId);
  }

  AppUser user(String id) => read(userByIdProvider(id))!;

  /// A new account that holds [role] and has nothing in its calendar. Leaves it
  /// signed in.
  AppUser join(String name, {Role role = Role.member}) {
    final session = read(sessionProvider.notifier);
    final id = session.signInWithPhone('98${(_joined++).toString().padLeft(8, '0')}', name).id;
    as(DemoAccounts.admin);
    read(usersProvider.notifier).setRole(id, role);
    as(id);
    return user(id);
  }

  /// A trek of Meera's that has been through approval.
  Trek listTrek([Trek draft = ridge]) {
    as(DemoAccounts.organiser);
    final trek = read(approvalsProvider.notifier).submitTrek(draft);
    as(DemoAccounts.admin);
    final request = read(pendingApprovalsProvider)
        .firstWhere((approval) => approval.trekId == trek.id);
    read(approvalsProvider.notifier).decide(request.id, true);
    return read(trekByIdProvider(trek.id))!;
  }

  /// A batch of Meera's on a trek of hers, [inDays] from now.
  Batch openBatch({
    Trek? trek,
    int inDays = 40,
    int days = 4,
    int capacity = 10,
    int offlineSeats = 0,
    int priceInr = 10000,
    String? leaderId,
  }) {
    final on = trek ?? listTrek(ridge.copyWith(avoidMonths: const []));
    as(DemoAccounts.organiser);
    final batches = read(batchesProvider.notifier);
    final batch = batches.create(
      trekId: on.id,
      start: now.plusDays(inDays),
      days: days,
      capacity: capacity,
      offlineSeats: offlineSeats,
      priceInr: priceInr,
      meetingPoint: 'Gate',
    );
    if (leaderId != null) batches.assignLeader(batch.id, leaderId);
    return read(batchByIdProvider(batch.id))!;
  }

  /// Books [friends] seats, and one for whoever is signed in unless [self] is
  /// false.
  Booking book(
    Batch batch, {
    int friends = 0,
    bool self = true,
    Extras extras = const Extras(),
    int? promisedInr,
  }) => read(bookingsProvider.notifier).book(
    batchId: batch.id,
    people: [
      if (self)
        Participant(name: read(currentUserProvider)?.name ?? 'Nobody', age: 30, isSelf: true),
      for (var i = 1; i <= friends; i++) Participant(name: 'Friend $i', age: 30),
    ],
    extras: extras,
    promisedInr: promisedInr,
  );
}

/// The store says no, and why.
Matcher refuses(Refusal reason) =>
    throwsA(isA<StoreRefusal>().having((refusal) => refusal.reason, 'reason', reason));

/// The role does not allow it.
final isDenied = throwsA(isA<PermissionDenied>());
