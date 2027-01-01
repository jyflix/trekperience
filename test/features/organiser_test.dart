import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/revenue.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/domain/json.dart';
import 'package:trekperience/domain/studio/studio_scene.dart';
import 'package:trekperience/features/organiser/assign_leaders_screen.dart';
import 'package:trekperience/features/organiser/assign_row.dart';
import 'package:trekperience/features/organiser/batch_editor_screen.dart';
import 'package:trekperience/features/organiser/batch_seed.dart';
import 'package:trekperience/features/organiser/batch_sheet.dart';
import 'package:trekperience/features/organiser/batches_screen.dart';
import 'package:trekperience/features/organiser/bookings_desk_screen.dart';
import 'package:trekperience/features/organiser/catalogue_entries.dart';
import 'package:trekperience/features/organiser/catalogue_screen.dart';
import 'package:trekperience/features/organiser/desk_entries.dart';
import 'package:trekperience/features/organiser/desk_ticket.dart';
import 'package:trekperience/features/organiser/needs.dart';
import 'package:trekperience/features/organiser/organiser_home_screen.dart';
import 'package:trekperience/features/organiser/payout_lines.dart';
import 'package:trekperience/features/organiser/payout_row.dart';
import 'package:trekperience/features/organiser/payouts_screen.dart';
import 'package:trekperience/features/organiser/studio_check.dart';
import 'package:trekperience/features/organiser/studio_map.dart';
import 'package:trekperience/features/organiser/trek_studio_screen.dart';

import '../support/app.dart';
import '../support/reading.dart';

const _meera = 'u-meera', _zoya = 'u-zoya', _member = 'u-ananya', _admin = 'u-kabir';
const _stanzin = 'u-stanzin', _newcomer = 'u-ishaan';

extension on ProviderContainer {
  /// Hands the phone to somebody else.
  void handTo(String userId) => read(sessionProvider.notifier).signInAs(userId);

  Batch batch(String id) => read(batchesProvider).firstWhere((batch) => batch.id == id);

  /// Somebody who has just become an organiser, and owns nothing yet.
  void startAfresh() {
    handTo(_admin);
    read(usersProvider.notifier).setRole(_newcomer, Role.organiser);
    handTo(_newcomer);
  }

  StudioDraftNotifier get studio => read(studioDraftProvider.notifier);
}

Finder _button(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is SunButton && widget.label == label) ||
      (widget is QuietButton && widget.label == label),
);

Finder _entry(String label) => find.byWidgetPredicate((w) => w is Entry && w.label == label);

Future<void> _tap(WidgetTester tester, Finder what, [int seconds = 2]) async {
  await tester.ensureVisible(what);
  await tester.pump();
  await tester.tap(what);
  await letSettle(tester, seconds);
}

Future<void> _type(WidgetTester tester, String label, String words) async {
  final field = _entry(label);
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, words);
  await tester.pump();
}

/// What stands on the phone, so that one phone can go through many hands.
final _onStage = ValueNotifier<Widget>(const Scaffold());

class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder(valueListenable: _onStage, builder: (context, screen, _) => screen);
}

Future<void> _show(WidgetTester tester, Widget screen) async {
  _onStage.value = screen;
  await letSettle(tester);
}

/// Two days from Sankri over a top, with nothing missing.
final _whole = StudioDraft(
  name: 'Test Ridge',
  state: 'Uttarakhand',
  region: TrekRegion.garhwal,
  district: 'Uttarkashi',
  baseName: 'Sankri',
  baseAltitudeM: 1950,
  baseAt: (lat: 31.0783, lng: 78.1847),
  days: const [
    StudioDay(key: 1, place: 'High Meadow', km: 6, hours: 4, altitudeM: 2900),
    StudioDay(
      key: 2,
      place: 'Sankri',
      km: 9.5,
      hours: 6,
      altitudeM: 1950,
      top: StudioTop(name: 'The Top', altitudeM: 3600),
    ),
  ],
  best: const {4, 5},
  safetyNote: 'The stream rises after noon. Cross it before ten.',
  sources: 'Walked it with two groups in October\nhttps://forest.example.in/test-ridge',
  checkedOn: DateTime(2026, 10, 14),
  tagline: 'A short way to a long view',
  story: 'Through oak and over grass to a ridge from where you see it all.',
  priceInr: 6500,
);

void main() {
  setUpAll(loadFonts);
  setUp(() => _onStage.value = const Scaffold());

  group('batches', () {
    testWidgets('a batch made in the editor can be booked by a member', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final trek = app.read(catalogueProvider).firstWhere((entry) => entry.canOpenBatch).trek;
      final known = {for (final batch in app.read(batchesProvider)) batch.id};
      app.read(batchSeedProvider.notifier).plant(trekId: trek.id, around: DateTime(2027, 4, 5));
      await _show(tester, const BatchEditorScreen());
      await _tap(tester, _button('Open this batch'));

      final made = app.read(batchesProvider).singleWhere((batch) => !known.contains(batch.id));
      expect(made.trekId, trek.id);
      expect(made.organiserId, _meera);

      app.handTo(_member);
      final booking = app
          .read(bookingsProvider.notifier)
          .book(
            batchId: made.id,
            people: const [Participant(name: 'Ananya Rao', age: 29)],
          );
      expect(booking.batchId, made.id);
      app.handTo(_meera);
      expect(app.read(headsProvider(made.id)), 1);
    });

    testWidgets('calling a batch off refunds everybody in full', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final batch = app
          .read(batchesProvider)
          .firstWhere(
            (batch) =>
                batch.organiserId == _meera &&
                batch.status == BatchStatus.open &&
                app.read(headsProvider(batch.id)) > 2,
          );
      final booked = [
        for (final booking in app.read(booksProvider).bookings)
          if (booking.batchId == batch.id && !booking.isCancelled) booking.id,
      ];
      unawaited(showBatch(tester.element(find.byType(_Stage)), batch.id));
      await letSettle(tester);
      await _tap(tester, find.text('Call off').last);
      await tester.ensureVisible(find.byType(SlideToConfirm));
      await tester.pump();
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      await letSettle(tester, 3);

      expect(app.batch(batch.id).status, BatchStatus.cancelled);
      for (final booking in app.read(booksProvider).bookings) {
        if (!booked.contains(booking.id)) continue;
        expect(booking.isCancelled, isTrue);
        expect(booking.refundInr, booking.fare.total);
      }
    });

    testWidgets('a leader who is away is refused in words, a free one is taken', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final busy = app
          .read(batchesProvider)
          .firstWhere(
            (batch) =>
                batch.leaderId == _stanzin &&
                batch.organiserId == _meera &&
                batch.status == BatchStatus.open,
          );
      final trek = app.read(trekByIdProvider(busy.trekId))!;
      final made = app
          .read(batchesProvider.notifier)
          .create(
            trekId: busy.trekId,
            start: busy.start.plusDays(1),
            days: trek.days,
            capacity: 10,
            priceInr: 9000,
            meetingPoint: 'The bus stand',
          );
      await _show(tester, const AssignLeadersScreen());
      await _tap(tester, find.text('Stanzin').last);
      final row = find.byWidgetPredicate((w) => w is AssignRow && w.departure.batch.id == made.id);
      expect(tester.widget<AssignRow>(row).clash, contains('Stanzin is on ${trek.name}'));
      await _tap(tester, row);
      expect(app.batch(made.id).leaderId, isNull);

      await _tap(tester, find.text('Stanzin').last);
      final free = app
          .read(leaderOptionsProvider(made.id))
          .firstWhere((option) => option.busyWith == null)
          .leader;
      await _tap(tester, find.text(free.firstName).last);
      await _tap(tester, row);
      expect(app.batch(made.id).leaderId, free.id);
    });
  });

  group('desk', () {
    testWidgets('finds a booking by its code and cancels it with a full refund', (tester) async {
      final app = await pumpScreen(
        tester,
        const BookingsDeskScreen(),
        as: _meera,
        tab: Routes.desk,
      );
      final entry = app
          .read(deskEntriesProvider)
          .firstWhere((e) => e.departure.isAhead && !e.booking.isCancelled);
      await tester.enterText(find.byType(TextField).first, entry.booking.code);
      await letSettle(tester);
      expect(find.byType(DeskTicket), findsOneWidget);

      await _tap(tester, find.byType(DeskTicket));
      await _tap(tester, find.text('Cancel it'));
      await tester.ensureVisible(find.byType(SlideToConfirm));
      await tester.pump();
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      await letSettle(tester, 3);
      final after = app
          .read(booksProvider)
          .bookings
          .firstWhere((booking) => booking.id == entry.booking.id);
      expect(after.isCancelled, isTrue);
      expect(after.refundInr, after.fare.total);
    });

    test('adds up what has to be ready, without the cancelled', () {
      Booking booking(String id, int heads, {bool cancelled = false}) => Booking(
        id: id,
        code: id,
        batchId: 'b',
        trekId: 't',
        userId: _member,
        people: [for (var i = 0; i < heads; i++) Participant(name: 'P$i', age: 30)],
        extras: const Extras(offloading: true, transport: true),
        fare: Fare.compute(pricePerHead: 9000, heads: heads, days: 3),
        status: cancelled ? BookingStatus.cancelled : BookingStatus.confirmed,
        createdAt: testNow,
      );
      final prep = Prep.of([booking('a', 2), booking('b', 1), booking('c', 4, cancelled: true)]);
      expect((prep.people, prep.rucksacks, prep.rides), (3, 3, 3));
      expect(prep.gear, isEmpty);
      expect(Prep.of([]).isNothing, isTrue);
    });
  });

  group('treks', () {
    testWidgets('a listing of their own can be paused and opened again', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _admin);
      app.read(approvalsProvider.notifier).decide('ap-phulara-ridge', true);
      app.handTo(_meera);
      await _show(tester, const CatalogueScreen());
      final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
      int at() => app.read(catalogueProvider).indexWhere((e) => e.trek.id == 'phulara-ridge');
      pages.jumpToPage(at());
      await letSettle(tester);
      await _tap(tester, find.byType(Switch));
      expect(app.read(trekByIdProvider('phulara-ridge'))!.status, TrekStatus.paused);
      // The stone moves along the rail, and the page goes with it.
      expect(pages.page!.round(), at());
      expect(find.textContaining('Nobody can find or book it'), findsOneWidget);
      await _tap(tester, find.byType(Switch));
      expect(app.read(trekByIdProvider('phulara-ridge'))!.status, TrekStatus.live);
    });

    testWidgets('a listing that came back shows why, and opens in the studio', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _admin);
      app
          .read(approvalsProvider.notifier)
          .decide('ap-phulara-ridge', false, 'The second camp has no water in May.');
      app.handTo(_meera);
      await _show(tester, const CatalogueScreen());
      expect(find.textContaining('no water in May'), findsOneWidget);
      await _tap(tester, _button('Put it right and send it again'));
      expect(pushed.last, Routes.studio);
      final draft = app.read(studioDraftProvider);
      expect(draft.trekId, 'phulara-ridge');
      // It was sent in without them, and an admin asks for them first.
      expect(
        [for (final gap in gapsIn(draft)) gap.words],
        ['Say where these facts come from.', 'Say on which day you checked them.'],
      );
    });

    testWidgets('a trek they did not list says who can pause it', (tester) async {
      final app = await pumpScreen(
        tester,
        const CatalogueScreen(),
        as: _meera,
        tab: Routes.catalogue,
      );
      final at = app.read(catalogueProvider).indexWhere((e) => !e.isOwn);
      tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(at);
      await letSettle(tester);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('only an admin can pause it'), findsOneWidget);
    });
  });

  group('studio', () {
    testWidgets('what is sent lands on the admin\'s desk, and a yes opens it', (tester) async {
      final app = await pumpScreen(tester, const TrekStudioScreen(), as: _meera);
      app.studio.put(_whole.copyWith(priceInr: () => null, step: StudioStep.send));
      await letSettle(tester);
      final price = find.byWidgetPredicate((w) => w is Entry && w.prefix == '₹');
      await tester.ensureVisible(price);
      await tester.enterText(price, '6500');
      await letSettle(tester, 1);
      expect(app.read(studioDraftProvider).priceInr, 6500);
      await _tap(tester, _button('Send it to an admin'));
      expect(find.text('Test Ridge is sent'), findsWidgets);
      expect(app.read(studioDraftProvider).isBlank, isTrue);

      app.handTo(_admin);
      final asked = app
          .read(approvalsProvider)
          .firstWhere(
            (approval) =>
                approval.kind == ApprovalKind.trekListing &&
                approval.isPending &&
                app.read(trekByIdProvider(approval.trekId!))?.name == 'Test Ridge',
          );
      app.read(approvalsProvider.notifier).decide(asked.id, true);
      final trek = app.read(trekByIdProvider(asked.trekId!))!;
      expect(trek.status, TrekStatus.live);
      expect(trek.organiserId, _meera);
      // What the organiser said, and not the day it was sent.
      expect(trek.checkedOn, '2026-10-14');
      expect(trek.sources, [
        'Walked it with two groups in October',
        'https://forest.example.in/test-ridge',
      ]);
      expect((trek.high.name, trek.high.altitudeM), ('The Top', 3600));
      expect(trek.itinerary.last.fromM, 2900);
      expect(trek.itinerary.last.title, 'High Meadow to Sankri over The Top');
    });

    testWidgets('a draft waits while the studio is closed', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      await _show(tester, const TrekStudioScreen());
      await _type(tester, 'Name of the trek', 'Half a Trek');
      await _show(tester, const Scaffold());
      await _show(tester, const TrekStudioScreen());
      expect(find.text('Half a Trek'), findsWidgets);
      // Nobody else finds it, and it is still there for whoever wrote it.
      app.handTo(_zoya);
      expect(app.read(studioDraftProvider).isBlank, isTrue);
      app.handTo(_meera);
      expect(app.read(studioDraftProvider).name, 'Half a Trek');
    });

    testWidgets('the button leads to the first thing that is missing', (tester) async {
      final app = await pumpScreen(tester, const TrekStudioScreen(), as: _meera);
      final days = [_whole.days.first.copyWith(km: () => null), _whole.days.last];
      app.studio.put(_whole.copyWith(days: days, step: StudioStep.send));
      await letSettle(tester);
      await _tap(tester, _button('Show me the first'));
      expect(app.read(studioDraftProvider).step, StudioStep.walk);
      expect(find.textContaining('Day 1 has no distance'), findsWidgets);
    });

    testWidgets('a tap on the map picks the state, the next one the place', (tester) async {
      final app = await pumpScreen(tester, const TrekStudioScreen(), as: _meera);
      final map = find.byType(StudioMap);
      await tester.ensureVisible(map);
      await letSettle(tester, 1);
      final frame = tester.getRect(find.descendant(of: map, matching: find.byType(IndiaMap)));
      // The middle of the map, islands and all, is in Chhattisgarh.
      await tester.tapAt(frame.center);
      await letSettle(tester);
      expect(app.read(studioDraftProvider).state, 'Chhattisgarh');
      expect(app.read(studioDraftProvider).baseAt, isNull);
      await tester.tapAt(frame.center);
      await letSettle(tester);
      final at = app.read(studioDraftProvider).baseAt!;
      expect(at.lat, inInclusiveRange(17, 25));
      expect(at.lng, inInclusiveRange(80, 85));

      // Close by too, one finger scrolls the page and leaves the map alone.
      final onMap = find.byType(IndiaMap);
      final now = tester.getRect(onMap);
      await tester.drag(onMap, const Offset(0, -80));
      await letSettle(tester);
      expect(tester.getRect(onMap).top, lessThan(now.top - 40));
      final there = tester.getRect(onMap);
      await tester.tapAt(there.center);
      await letSettle(tester);
      expect(app.read(studioDraftProvider).baseAt!.lat, closeTo(at.lat, .01));

      // Two fingers move it, and the next tap lands on what is there now.
      final one = await tester.startGesture(there.center - const Offset(30, 0), pointer: 21);
      final two = await tester.startGesture(there.center + const Offset(30, 0), pointer: 22);
      for (var i = 0; i < 8; i++) {
        await one.moveBy(const Offset(0, 10));
        await two.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await one.up();
      await two.up();
      await letSettle(tester);
      expect(tester.getRect(onMap), there);
      await tester.tapAt(there.center);
      await letSettle(tester);
      expect(app.read(studioDraftProvider).baseAt!.lat, greaterThan(at.lat + .2));
    });

    test('says in words what cannot be', () {
      String words(StudioDraft draft) => gapsIn(draft).map((gap) => gap.words).join(' ');
      expect(gapsIn(_whole), isEmpty);
      final [first, last] = _whole.days;
      expect(
        words(
          _whole.copyWith(
            days: [
              first.copyWith(km: () => 30),
              last,
            ],
          ),
        ),
        contains('Nobody walks that fast'),
      );
      expect(
        words(
          _whole.copyWith(
            days: [
              first,
              last.copyWith(top: () => const StudioTop(name: 'Low', altitudeM: 2000)),
            ],
          ),
        ),
        contains('below where it starts or ends'),
      );
      expect(
        words(_whole.copyWith(baseAltitudeM: () => 9100)),
        contains(asWritten('The trailhead cannot be at 9,100 m')),
      );
      expect(words(_whole.copyWith(access: Access.permitOnly)), contains('needs a permit'));
      expect(words(const StudioDraft()), contains('Give the trek a name'));
    });

    test('altitude risk follows the highest night', () {
      StudioDraft sleeping(int metres) => _whole.copyWith(
        days: [
          _whole.days.first.copyWith(altitudeM: () => metres),
          _whole.days.last,
        ],
      );
      expect(amsRiskOf(sleeping(2900)), AmsRisk.low);
      expect(amsRiskOf(sleeping(3200)), AmsRisk.moderate);
      expect(amsRiskOf(sleeping(3900)), AmsRisk.high);
      const coast = StudioDraft(
        baseAltitudeM: 10,
        days: [StudioDay(key: 1, km: 8, hours: 4, altitudeM: 15)],
      );
      expect(amsRiskOf(coast), AmsRisk.none);
    });

    test('the world comes out of the facts, and the dice keep to the land', () {
      expect(_whole.scene.land, Landform.alpine);
      expect(_whole.scene.landmarks, contains(Landmark.tents));
      final coast = _whole.copyWith(
        region: () => TrekRegion.westernGhats,
        baseAltitudeM: () => 5,
        days: const [StudioDay(key: 1, place: 'Om', km: 8, hours: 4, altitudeM: 10)],
      );
      expect(coast.scene.land, Landform.coast);
      expect(coast.scene.landmarks, contains(Landmark.sea));
      expect(coast.scene.snowline, 0);
      final dice = math.Random(3);
      for (var i = 0; i < 200; i++) {
        final rolled = rollScene(_whole.scene, dice);
        expect(rolled.land, Landform.alpine);
        expect(rolled.flora, isNot(Flora.palm));
        expect(rollScene(coast.scene, dice).snowline, 0);
      }
    });

    test('a shipped trek survives the way through a draft', () {
      for (final trek in catalogTreks) {
        final again = StudioDraft.of(trek).toTrek();
        expect(again.days, trek.days, reason: trek.name);
        expect(again.high.altitudeM, trek.high.altitudeM, reason: trek.name);
        expect(again.distanceKm, closeTo(trek.distanceKm, .6), reason: trek.name);
        final km = [for (final point in again.waypoints) point.km];
        expect(km.first, 0);
        for (var i = 1; i < km.length; i++) {
          expect(km[i], greaterThan(km[i - 1]), reason: trek.name);
        }
      }
    });

    test('a draft reads back as it was written', () {
      for (final draft in [
        const StudioDraft(),
        _whole.copyWith(
          highAt: () => (lat: 31.1, lng: 78.2),
          permits: const [Permit(name: 'Forest permit', where: 'Sankri')],
          ownScene: () => _whole.scene,
          step: StudioStep.words,
          seen: {StudioStep.where, StudioStep.words},
        ),
        for (final trek in catalogTreks) StudioDraft.of(trek),
      ]) {
        final again = StudioDraft.fromJson(jsonDecode(jsonEncode(draft.toJson())) as Json);
        expect(again.toJson(), draft.toJson(), reason: draft.name);
        expect(jsonEncode(again.toTrek().toJson()), jsonEncode(draft.toTrek().toJson()));
      }
      expect(StudioDraft.fromJson(const {}).isBlank, isTrue);
    });

    test('reads coordinates as maps apps write them', () {
      expect(placeIn('30.9931, 78.5213'), (lat: 30.9931, lng: 78.5213));
      expect(placeIn('30.9931° N 78.5213° E'), (lat: 30.9931, lng: 78.5213));
      expect(placeIn('78.5213, 30.9931'), isNull);
      expect(placeIn('51.5, 0.12'), isNull);
    });
  });

  group('money', () {
    testWidgets('on its way is what the store says is due', (tester) async {
      final app = await pumpScreen(tester, const PayoutsScreen(), as: _meera);
      final lines = app.read(payoutLinesProvider);
      final books = app.read(booksProvider);
      final due = nextPayouts(books.batches, books.bookings, testNow);
      expect(sumOf(lines.where((l) => !l.isPaid)), due.fold(0, (sum, p) => sum + p.amountInr));
      expect(sumOf(lines), books.bookings.fold(0, (sum, booking) => sum + takingsOf(booking)));
      expect(find.textContaining('No real money moves in this demo'), findsOneWidget);
    });

    testWidgets('an admin sees every company by name', (tester) async {
      final app = await pumpScreen(tester, const PayoutsScreen(), as: _admin);
      final companies = {for (final line in app.read(payoutLinesProvider)) line.company};
      expect(companies.length, greaterThan(1));
      await tester.ensureVisible(find.byType(PayoutRow).first);
      final first = app.read(payoutLinesProvider).first;
      expect(find.textContaining(first.company), findsWidgets);
    });
  });

  testWidgets('nothing of another organiser turns up', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _zoya);
    final mine = {
      for (final batch in app.read(batchesProvider))
        if (batch.organiserId == _zoya) batch.id,
    };
    expect(mine, isNotEmpty);
    expect(app.read(deskEntriesProvider).every((e) => mine.contains(e.booking.batchId)), isTrue);
    expect(app.read(payoutLinesProvider).every((line) => mine.contains(line.batch.id)), isTrue);
    for (final entry in app.read(catalogueProvider)) {
      expect(entry.departures.every((d) => mine.contains(d.batch.id)), isTrue);
      expect(entry.trek.organiserId, anyOf(isNull, _zoya));
    }
    expect(app.read(catalogueProvider).any((e) => e.trek.id == 'phulara-ridge'), isFalse);
    await _show(tester, const OrganiserHomeScreen());
    expect(find.textContaining('Kedar Ridge'), findsNothing);
    expect(app.read(needsProvider).any((need) => need.title.contains('Phulara')), isFalse);
  });

  for (final (name, screen, words) in const [
    ('home', OrganiserHomeScreen(), 'Your first group is three steps away'),
    ('batches', BatchesScreen(), null),
    ('editor', BatchEditorScreen(), null),
    ('assign', AssignLeadersScreen(), null),
    ('desk', BookingsDeskScreen(), null),
    ('catalogue', CatalogueScreen(), 'No trek of yours yet'),
    ('studio', TrekStudioScreen(), 'A new trek'),
    ('payouts', PayoutsScreen(), 'Nothing earned yet'),
  ]) {
    testWidgets('$name has something to say to a brand-new organiser', (tester) async {
      final app = await pumpScreen(
        tester,
        const _Stage(),
        as: _admin,
        size: const Size(320, 640),
        textScale: 1.6,
        still: true,
        dark: true,
      );
      app.startAfresh();
      await _show(tester, screen);
      if (words != null) expect(find.text(words), findsWidgets);
      expect(find.byWidgetPredicate((w) => w is SunButton || w is QuietButton), findsWidgets);
    });
  }
}
