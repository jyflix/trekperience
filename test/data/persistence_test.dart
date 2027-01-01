import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The fake for the plugin's platform side comes with the plugin.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/reset.dart';
import 'package:trekperience/data/store/revenue.dart';
import 'package:trekperience/data/store/reviews.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/data/store/trail_reports.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/data/store/world.dart';
import 'package:trekperience/domain/json.dart';

import 'phone.dart';

void main() {
  test('everything is still there after a restart', () async {
    final phone = Phone();
    final (member, trekId) = _useEverything(phone);
    final before = _state(phone, trekId);
    final trip = phone.read(nextTripProvider)!.booking.id;
    await phone.restart();

    expect(phone.storage.raw.keys.toSet(), {
      ..._sharedKeys,
      'saved.$member',
      'packing.$trekId.$trip.$member',
      'permits.$trekId.$trip.$member',
      'training.$member',
      'lessons.$member',
    });
    final after = _state(phone, trekId);
    for (final MapEntry(:key, :value) in before.entries) {
      expect(after[key], value, reason: key);
    }
    expect(phone.read(currentUserProvider)!.id, member);
  });

  test('a half-written listing waits for whoever wrote it, and goes with the demo', () async {
    final phone = Phone()..as(DemoAccounts.organiser);
    phone.read(studioDraftProvider.notifier)
      ..change((draft) => draft.copyWith(name: 'Deoria Tal Loop', story: 'Oak, then water.'))
      ..go(StudioStep.words);
    await phone.restart();
    final draft = phone.read(studioDraftProvider);
    expect(draft.name, 'Deoria Tal Loop');
    expect(draft.story, 'Oak, then water.');
    expect(draft.step, StudioStep.words);
    phone.as('u-zoya');
    expect(phone.read(waitingDraftProvider), isNull);
    phone.as(DemoAccounts.organiser);
    expect(phone.read(waitingDraftProvider)!.calledSoFar, 'Deoria Tal Loop');

    for (final payload in const ['{broken', '42', '[]', '{}', '{"days":[1,{}],"baseAt":"here"}']) {
      final key = phone.storage.raw.keys.singleWhere((key) => key.startsWith('listing'));
      final bad = _phoneWith({...phone.storage.raw, key: payload})..as(DemoAccounts.organiser);
      expect(bad.read(studioDraftProvider).days, isNotEmpty, reason: payload);
    }

    await phone.read(demoResetProvider)();
    phone.as(DemoAccounts.organiser);
    expect(phone.read(studioDraftProvider).isBlank, isTrue);
  });

  group('a damaged store', () {
    late Map<String, String> good;
    setUpAll(() async {
      final phone = Phone();
      _useEverything(phone);
      await pumpEventQueue();
      good = {...phone.storage.raw};
    });

    const damage = ['{broken', 'null', '42', '"text"', '[]', '{}', '[1, "two", null, [], {}]'];

    test('never stops the app from opening, whatever is in it', () {
      for (final payload in damage) {
        _lookAround(_phoneWith({for (final key in good.keys) key: payload}));
      }
    });

    test('never stops the app from opening when one key is gone bad', () {
      for (final key in good.keys) {
        for (final payload in const ['{broken', '[1, "two", null, [], {}]']) {
          _lookAround(_phoneWith({...good, key: payload}), accounts: const [DemoAccounts.member]);
        }
      }
    });

    test('costs only the list that was damaged', () {
      final phone = _phoneWith({...good, 'posts': '{broken'});
      final fresh = Phone();
      expect(_ids(phone.read(postsProvider)), _ids(fresh.read(postsProvider)));
      expect(phone.read(bookingsProvider).length, fresh.read(bookingsProvider).length + 1);
      expect(phone.read(settingsProvider).themeMode, 'dark');
    });

    test('can be used again straight away', () async {
      final phone = _phoneWith({for (final key in good.keys) key: '{broken'})
        ..as(DemoAccounts.member);
      final post = phone.read(postsProvider.notifier).add(text: 'Still here');
      await phone.restart();
      expect(phone.read(postsProvider).first.id, post.id);
    });
  });

  group('what an older version saved', () {
    /// A phone that has been used, whose [key] holds what [old] makes of it.
    Future<Phone> upgraded(Phone phone, String key, Json Function(Json item) old) async {
      await pumpEventQueue();
      final items = (jsonDecode(phone.storage.raw[key]!) as List).cast<Json>();
      return _phoneWith({
        ...phone.storage.raw,
        key: jsonEncode([for (final item in items) old(item)]),
      });
    }

    test('bills that name people find them on the booking', () async {
      final phone = Phone();
      final batch = phone.openBatch();
      final me = phone.join('Asha');
      final booking = phone.book(batch, friends: 2);
      final people = [for (final person in booking.people) person.id];
      final expenses = phone.read(expensesProvider.notifier);
      expenses.add(
        groupId: booking.id,
        title: 'Jeep',
        amountInr: 900,
        paidBy: people.first,
        among: people,
      );
      expenses.payBack(booking.id, (from: people[1], to: people[0], amountInr: 300));
      final before = [
        for (final bill in phone.read(expensesForProvider(booking.id))) bill.toJson(),
      ];

      final names = {for (final person in booking.people) person.id: person.name};
      final next = await upgraded(phone, 'expenses', (bill) {
        if (bill['groupId'] != booking.id) return bill;
        return {
          ...bill,
          'paidBy': names[bill['paidBy']],
          'among': [for (final id in bill['among']! as List) names[id]],
        }..remove('isPayback');
      });
      next.as(me.id);
      expect([
        for (final bill in next.read(expensesForProvider(booking.id))) bill.toJson(),
      ], before);
    });

    test('a post that was taken down stays down, for a reason nobody kept', () async {
      final phone = Phone()..as(DemoAccounts.member);
      final post = phone.read(postsProvider.notifier).add(text: 'Hello');
      final next = await upgraded(phone, 'posts', (saved) {
        return {...saved, 'hidden': saved['id'] == post.id}..remove('takedown');
      });
      next.as(DemoAccounts.admin);
      final down = next.read(hiddenPostsProvider).single;
      expect(down.id, post.id);
      expect((down.takedown!.reason, down.takedown!.byId, down.takedown!.at), ('', null, null));
    });

    test('a switch is as it was left, by somebody', () {
      final phone = _phoneWith({'flags': '{"campfireOpen": false}'});
      expect(phone.read(flagsProvider), const AppFlags(campfireOpen: false));
      expect(phone.read(flagsProvider).flips, isEmpty);
    });
  });

  test('the switches remember who flipped them, each on its own', () async {
    final phone = Phone()..as(DemoAccounts.admin);
    final flags = phone.read(flagsProvider.notifier);
    final first = phone.now;
    flags.set(const AppFlags(campfireOpen: false));
    phone.now = first.add(const Duration(hours: 2));
    flags.set(const AppFlags(campfireOpen: false, sosDrill: true));
    await phone.restart();
    expect(phone.read(flagsProvider).flips, {
      Flag.campfire: (byId: DemoAccounts.admin, at: first),
      Flag.sosDrill: (byId: DemoAccounts.admin, at: phone.now),
    });
  });

  group('the demo world', () {
    DateTime trailStart(Phone phone) => phone
        .read(batchesProvider)
        .singleWhere((batch) => batch.status == BatchStatus.onTrail)
        .start;

    test('is made afresh on every launch until somebody changes it', () async {
      final phone = Phone();
      expect(trailStart(phone), DateTime(2026, 5, 14));
      phone.as(DemoAccounts.leader);
      phone.read(settingsProvider.notifier).change((it) => it.copyWith(feet: true));
      phone.now = DateTime(2026, 5, 20, 8);
      await phone.restart();
      expect(trailStart(phone), DateTime(2026, 5, 19));
      expect(phone.read(worldAgeProvider), 0);
      expect(phone.read(currentUserProvider)!.id, DemoAccounts.leader);
    });

    test('then stays as it was, so that no two lists disagree', () async {
      final phone = Phone()..as(DemoAccounts.member);
      phone.read(postsProvider.notifier).toggleShabash(phone.read(feedProvider).last.id);
      phone.now = DateTime(2026, 5, 20, 8);
      await phone.restart();
      // Batches were never saved, and yet they match the posts that were.
      expect(phone.storage.raw, isNot(contains('batches')));
      expect(trailStart(phone), DateTime(2026, 5, 14));
      expect(phone.read(worldAgeProvider), 5);
    });

    test('starts over when asked, as if today were the first day', () async {
      final phone = Phone();
      final (member, _) = _useEverything(phone);
      phone.read(settingsProvider.notifier).toggleCompare(catalogTreks.first.id);
      await phone.restart();
      phone.now = DateTime(2026, 8, 2, 21);

      await phone.read(demoResetProvider)();
      void checkFresh() {
        expect(phone.read(sessionProvider).isSignedIn, isFalse);
        expect(phone.read(userByIdProvider(member)), isNull);
        expect(phone.read(flagsProvider).campfireOpen, isTrue);
        expect(trailStart(phone), DateTime(2026, 8, 1));
        expect(phone.read(worldAgeProvider), 0);
        final settings = phone.read(settingsProvider);
        expect((settings.themeMode, settings.feet), ('dark', true));
        expect(settings.compareIds, isEmpty);
      }

      checkFresh();
      await phone.restart();
      checkFresh();
      expect(phone.storage.raw.keys, ['settings']);
    });
  });

  test('treks that come with the app are not saved, only whether they are paused', () async {
    final trek = catalogTreks.first;
    final phone = Phone()..as(DemoAccounts.admin);
    phone.read(treksProvider.notifier).setPaused(trek.id, true);
    await phone.restart();
    expect(phone.read(trekByIdProvider(trek.id))!.status, TrekStatus.paused);
    expect(phone.read(trekByIdProvider(trek.id))!.story, trek.story);
    expect(phone.read(liveTreksProvider).map((it) => it.id), isNot(contains(trek.id)));
    expect(phone.storage.raw['treks'], isNot(contains(jsonEncode(trek.story))));
  });

  test('a change that touches many lists writes each of them once', () async {
    final storage = _CountingStore();
    final phone = Phone(storage: storage);
    final batch = phone.openBatch();
    phone.join('Asha');
    _lookAround(phone, accounts: [phone.read(currentUserProvider)!.id]);
    await pumpEventQueue();
    storage.written.clear();

    phone.book(batch);
    expect(storage.written, isEmpty);
    await pumpEventQueue();
    expect(storage.written, containsAll(['bookings', 'users', 'notices']));
    expect(storage.written.toSet(), hasLength(storage.written.length));
  });

  group('on a real phone', () {
    setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());

    test('values come back after a restart', () async {
      final store = await PrefsJsonStore.open();
      expect(store.read('posts'), isNull);
      store
        ..write('posts', [
          {'id': 'po-1'},
        ])
        ..write('session', {'userId': 'u-1'})
        ..write('session', null);
      expect(store.read('posts'), [
        {'id': 'po-1'},
      ]);
      await pumpEventQueue();
      final again = await PrefsJsonStore.open();
      expect(again.read('posts'), store.read('posts'));
      expect(again.read('session'), isNull);
    });

    test('clearing leaves what belongs to others', () async {
      await SharedPreferencesAsync().setString('AppleLanguages', 'hi');
      final store = await PrefsJsonStore.open();
      store.write('posts', const []);
      await store.clear();
      expect(store.read('posts'), isNull);
      expect(await SharedPreferencesAsync().getString('AppleLanguages'), 'hi');
    });

    test('a damaged file does not keep the app from starting', () async {
      SharedPreferencesAsyncPlatform.instance = _DamagedPreferences();
      final store = await PrefsJsonStore.open();
      store.write('session', {'userId': 'u-1'});
      expect(store.read('session'), {'userId': 'u-1'});
    });
  });
}

/// What a phone does when it cannot read its preferences any more.
base class _DamagedPreferences extends InMemorySharedPreferencesAsync {
  _DamagedPreferences() : super.empty();

  @override
  Future<Map<String, Object>> getPreferences(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) => throw PlatformException(code: 'CorruptionException');
}

const _sharedKeys = {
  'session',
  'users',
  'audit',
  'notices',
  'announcements',
  'settings',
  'flags',
  'treks',
  'reviews',
  'batches',
  'bookings',
  'health',
  'headcounts',
  'rooms',
  'incidents',
  'posts',
  'trail-reports',
  'approvals',
  'journal',
  'expenses',
  'world',
};

/// Changes every list there is, and leaves a new member signed in.
(String memberId, String trekId) _useEverything(Phone phone) {
  final leader = phone.join('Lata', role: Role.leader);
  final batch = phone.openBatch(inDays: 20, leaderId: leader.id);
  final trekId = batch.trekId;
  final member = phone.join('Asha');
  final booking = phone.book(
    batch,
    friends: 1,
    extras: const Extras(offloading: true, transport: true),
  );
  phone
    ..read(savedTreksProvider.notifier).toggle(trekId)
    ..read(packingProvider(trekId).notifier).toggle('boots')
    ..read(packingProvider(trekId).notifier).addCustom('Mug')
    ..read(permitsDoneProvider(trekId).notifier).toggle('Forest permit')
    ..read(trainingProvider.notifier).toggle('first')
    ..read(learnProvider.notifier).complete(lessons.first.id, 1)
    ..read(expensesProvider.notifier).add(
      groupId: booking.id,
      title: 'Jeep',
      amountInr: 901,
      paidBy: booking.people.first.id,
      among: [for (final person in booking.people) person.id],
    )
    ..read(reviewsProvider.notifier).add(trekId: trekId, rating: 4, text: 'Steep and kind.')
    ..read(postsProvider.notifier).add(
      kind: PostKind.buddy,
      text: 'Two seats from Pune',
      trekId: trekId,
      photo: '/photos/1.jpg',
      scene: const SceneSpec(seed: 3, land: Landform.coast, ground: Ground.sand),
      buddy: BuddyPlan(fromCity: 'Pune', date: batch.start, seats: 2, mode: 'Train'),
    )
    ..read(trailReportsProvider.notifier)
        .add(trekId: trekId, condition: TrailCondition.mud, text: 'Wet below the bridge.')
    ..read(journalProvider.notifier).add(
      trekId: trekId,
      startedAt: phone.now.subtract(const Duration(days: 3)),
      duration: const Duration(hours: 5, minutes: 7, seconds: 9),
      distanceKm: 11.4,
      ascentM: 620,
      maxAltitudeM: 2950,
      notes: 'Clouds all day',
      photos: const ['/photos/2.jpg'],
      spotted: const {'Himalayan monal'},
    )
    ..read(roomProvider(batch.id).notifier).send('Namaste')
    ..read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.injury, note: 'Blister', lat: 30.1, lng: 79.2, altitudeM: 2810)
    ..read(settingsProvider.notifier).change((it) => it.copyWith(themeMode: 'dark', feet: true))
    ..as(leader.id)
    ..read(healthProvider.notifier).add(
      batchId: batch.id,
      participantId: booking.people.first.id,
      spo2: 91,
      pulse: 88,
      score: const LakeLouise(headache: 1, fatigue: 1),
      altitudeM: 3200,
      note: 'Resting',
    )
    ..read(bookingsProvider.notifier).checkIn(booking.id, booking.people.first.id)
    ..read(headcountsProvider.notifier).record(batchId: batch.id, here: const {})
    ..as(DemoAccounts.admin)
    ..read(announcementsProvider.notifier).publish(
      level: AdvisoryLevel.advisory,
      title: 'Rain',
      body: 'Carry covers',
      audience: const {Role.member, Role.leader},
    )
    ..read(flagsProvider.notifier).set(const AppFlags(campfireOpen: false))
    ..as(member.id);
  return (member.id, trekId);
}

/// All there is to remember, in words that can be compared. Every field of a
/// model is in its JSON.
Map<String, String> _state(Phone phone, String trekId) => {
  'session': jsonEncode(phone.read(sessionProvider).toJson()),
  'settings': jsonEncode(phone.read(settingsProvider).toJson()),
  'flags': jsonEncode(phone.read(flagsProvider).toJson()),
  'users': jsonEncode([for (final it in phone.read(usersProvider)) it.toJson()]),
  'audit': jsonEncode([for (final it in phone.read(auditProvider)) it.toJson()]),
  'notices': jsonEncode([for (final it in phone.read(noticesProvider)) it.toJson()]),
  'announcements': jsonEncode([for (final it in phone.read(announcementsProvider)) it.toJson()]),
  'treks': jsonEncode([for (final it in phone.read(treksProvider)) it.toJson()]),
  'reviews': jsonEncode([for (final it in phone.read(reviewsProvider)) it.toJson()]),
  'batches': jsonEncode([for (final it in phone.read(batchesProvider)) it.toJson()]),
  'bookings': jsonEncode([for (final it in phone.read(bookingsProvider)) it.toJson()]),
  'health': jsonEncode([for (final it in phone.read(healthProvider)) it.toJson()]),
  'headcounts': jsonEncode([for (final it in phone.read(headcountsProvider)) it.toJson()]),
  'rooms': jsonEncode([for (final it in phone.read(roomMessagesProvider)) it.toJson()]),
  'incidents': jsonEncode([for (final it in phone.read(incidentsProvider)) it.toJson()]),
  'posts': jsonEncode([for (final it in phone.read(postsProvider)) it.toJson()]),
  'reports': jsonEncode([for (final it in phone.read(trailReportsProvider)) it.toJson()]),
  'approvals': jsonEncode([for (final it in phone.read(approvalsProvider)) it.toJson()]),
  'journal': jsonEncode([for (final it in phone.read(journalProvider)) it.toJson()]),
  'expenses': jsonEncode([for (final it in phone.read(expensesProvider)) it.toJson()]),
  'saved': jsonEncode([...phone.read(savedTreksProvider)]),
  'packing': jsonEncode(phone.read(packingProvider(trekId)).toJson()),
  'permits': jsonEncode([...phone.read(permitsDoneProvider(trekId))]),
  'training': jsonEncode([...phone.read(trainingProvider)]),
  'lessons': jsonEncode(phone.read(learnProvider)),
};

Phone _phoneWith(Map<String, String> raw) => Phone(storage: MemoryJsonStore(raw));

Iterable<String> _ids(List<Post> posts) => posts.map((post) => post.id);

/// Reads what the screens read, as each of [accounts]. Only there to throw.
void _lookAround(
  Phone phone, {
  List<String?> accounts = const [
    null,
    DemoAccounts.explorer,
    DemoAccounts.member,
    DemoAccounts.leader,
    DemoAccounts.organiser,
    DemoAccounts.admin,
  ],
}) {
  // Whoever was signed in when the app closed.
  phone.read(currentUserProvider);
  for (final id in accounts) {
    if (id == null || phone.read(userByIdProvider(id)) != null) phone.as(id);
    phone
      ..read(unreadCountProvider)
      ..read(activeAnnouncementsProvider)
      ..read(auditProvider)
      ..read(onTrailBatchProvider)
      ..read(myBatchesProvider)
      ..read(nextTripProvider)
      ..read(myBookingsProvider)
      ..read(feedProvider)
      ..read(reportedPostsProvider)
      ..read(hiddenPostsProvider)
      ..read(pendingApprovalsProvider)
      ..read(myApprovalsProvider)
      ..read(visibleIncidentsProvider)
      ..read(mySosProvider)
      ..read(myLogsProvider)
      ..read(passportProvider)
      ..read(trainingProvider)
      ..read(learnProvider)
      ..read(savedTreksProvider)
      ..read(worldAgeProvider);
    for (final trek in phone.read(treksProvider)) {
      phone
        ..read(openBatchesForProvider(trek.id))
        ..read(reviewsForProvider(trek.id))
        ..read(trailReportsForProvider(trek.id))
        ..read(packingListProvider(trek.id))
        ..read(packingProvider(trek.id));
    }
    for (final batch in phone.read(batchesProvider).take(20)) {
      phone
        ..read(rosterProvider(batch.id))
        ..read(batchHealthProvider(batch.id))
        ..read(roomProvider(batch.id))
        ..read(leaderOptionsProvider(batch.id))
        ..read(seatsLeftProvider(batch.id));
    }
    for (final trip in phone.read(myTripsProvider)) {
      phone.read(expensesForProvider(trip.booking.id));
    }
    final (:batches, :bookings) = phone.read(booksProvider);
    bookings.forEach(takingsOf);
    revenueByMonth(bookings, phone.now);
    occupancy(batches, bookings);
    headsByRegion(bookings, phone.read(treksProvider));
    topTreks(bookings, phone.read(treksProvider));
    nextPayouts(batches, bookings, phone.now);
  }
}

class _CountingStore extends MemoryJsonStore {
  final written = <String>[];

  @override
  void write(String key, Object? json) {
    written.add(key);
    super.write(key, json);
  }
}
