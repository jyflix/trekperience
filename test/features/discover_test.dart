import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/stone_badge.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/util/format.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/gear_for.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/discover/compare_facts.dart';
import 'package:trekperience/features/discover/compare_screen.dart';
import 'package:trekperience/features/discover/explore_screen.dart';
import 'package:trekperience/features/discover/home_find.dart';
import 'package:trekperience/features/discover/home_plan.dart';
import 'package:trekperience/features/discover/home_prepare.dart';
import 'package:trekperience/features/discover/home_screen.dart';
import 'package:trekperience/features/discover/saved_screen.dart';
import 'package:trekperience/features/discover/season_bar.dart';
import 'package:trekperience/features/discover/season_data.dart';
import 'package:trekperience/features/discover/season_dial_screen.dart';
import 'package:trekperience/features/discover/season_stones.dart';
import 'package:trekperience/features/discover/trek_deck.dart';
import 'package:trekperience/features/discover/trek_filter.dart';
import 'package:trekperience/features/discover/trek_status.dart';
import 'package:trekperience/features/discover/twin_profile.dart';
import 'package:trekperience/features/prepare/packing_plan.dart';

import '../support/app.dart';
import '../support/moments.dart';
import '../support/reading.dart';

Trek trekOf(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

/// Dates on sale for the treks in [dates], and the same fitness for all.
TrekDesk deskWith([Map<String, List<DateTime>> dates = const {}]) =>
    TrekDesk(datesOf: (trek) => dates[trek.id] ?? const [], fitOf: (trek) => 100 - trek.days * 5);

List<String> idsFor(TrekQuery query, {TrekDesk? desk, TrekSort sort = TrekSort.season}) => [
  for (final trek in findTreks(catalogTreks, query, desk ?? deskWith(), sort: sort, thisMonth: 1))
    trek.id,
];

String metres(num m) => Format.altitude(m);

/// Ananya's booking of Brahmatal, moved to begin on [start].
Override brahmatalFrom(DateTime start) => nextTripProvider.overrideWith((ref) {
  final trip = ref.watch(myTripsProvider).firstWhere((trip) => trip.trek.id == 'brahmatal');
  return Trip(
    booking: trip.booking,
    batch: trip.batch.copyWith(start: start),
    trek: trip.trek,
  );
});

void cancelTrips(ProviderContainer world) {
  while (world.read(nextTripProvider) != null) {
    world.read(bookingsProvider.notifier).cancel(world.read(nextTripProvider)!.booking.id);
  }
}

void main() {
  setUpAll(loadFonts);

  group('search', () {
    test('finds a trek by name, state, region and what is on the way', () {
      expect(idsFor(const TrekQuery(text: 'brahmatal')), ['brahmatal']);
      expect(idsFor(const TrekQuery(text: 'Meghalaya')), contains('double-decker-root-bridge'));
      expect(idsFor(const TrekQuery(text: 'sahyadri')), contains('kalsubai'));
      expect(idsFor(const TrekQuery(text: 'zzzz')), isEmpty);
    });

    test('forgives how a name is spelt', () {
      expect(idsFor(const TrekQuery(text: 'Har Ki Doon')), contains('har-ki-dun'));
      expect(idsFor(const TrekQuery(text: 'goecha la')), contains('goechala'));
      expect(nearestName(catalogTreks, 'kedarkhanta')?.id, 'kedarkantha');
      expect(nearestName(catalogTreks, 'zzzz'), isNull);
    });
  });

  group('filters', () {
    test('keep what was asked for, and only that', () {
      for (final trek in findTreks(
        catalogTreks,
        const TrekQuery(month: 1, heights: {HeightBand.middle}, firstTrek: true),
        deskWith(),
        thisMonth: 7,
      )) {
        expect(trek.isInSeason(1), isTrue, reason: trek.id);
        expect(trek.high.altitudeM, inInclusiveRange(2500, 3999), reason: trek.id);
        expect(trek.beginnerFriendly, isTrue, reason: trek.id);
      }
      expect(
        idsFor(const TrekQuery(stays: TrekQuery.aWeekend)).map(trekOf).map((trek) => trek.days),
        everyElement(lessThanOrEqualTo(3)),
      );
    });

    test('a date has to fall in the month that was asked for', () {
      final desk = deskWith({
        'brahmatal': [DateTime(2027, 1, 15)],
        'sandakphu': [DateTime(2027, 3, 12)],
      });
      expect(idsFor(const TrekQuery(withDates: true), desk: desk), hasLength(2));
      expect(idsFor(const TrekQuery(withDates: true, month: 3), desk: desk), ['sandakphu']);
    });

    test('name the one to let go of when nothing is left', () {
      const query = TrekQuery(month: 1, heights: {HeightBand.high});
      expect(idsFor(query), isEmpty);
      final way = loosen(catalogTreks, query, deskWith())!;
      expect(way.count, greaterThan(0));
      expect(idsFor(way.query), hasLength(way.count));
    });
  });

  group('order', () {
    test('in season and open comes before shut, and both before out of season', () {
      final ids = idsFor(const TrekQuery());
      expect(ids, hasLength(catalogTreks.length));
      expect(ids.indexOf('brahmatal'), lessThan(ids.indexOf('kedarkantha')));
      expect(ids.indexOf('kedarkantha'), lessThan(ids.indexOf('valley-of-flowers')));
    });

    test('by height, days and price', () {
      final tops = idsFor(const TrekQuery(), sort: TrekSort.height).map(trekOf);
      expect(tops.first.id, 'friendship-peak');
      final days = [
        for (final id in idsFor(const TrekQuery(), sort: TrekSort.days)) trekOf(id).days,
      ];
      expect(days, [...days]..sort());
      final prices = [
        for (final id in idsFor(const TrekQuery(), sort: TrekSort.price)) trekOf(id).priceFromInr,
      ];
      expect(prices, [...prices]..sort());
    });

    test('nobody is fit for a closed trek', () {
      expect(trekOf(idsFor(const TrekQuery(), sort: TrekSort.fits).last).isClosed, isTrue);
    });
  });

  group('two treks', () {
    Answer answer(String a, String b) => answerFor(trekOf(a), trekOf(b), month: 1, height: metres);

    test('the one that may be walked wins over the one that may not', () {
      expect(answer('kedarkantha', 'brahmatal').pick, Side.b);
      expect(answer('kedarkantha', 'brahmatal').why, contains('restricted'));
      expect(answer('kashmir-great-lakes', 'chadar').pick, isNull);
    });

    test('without a profile it only says which is gentler', () {
      final gentle = answer('goechala', 'rajmachi');
      expect(gentle.pick, Side.b);
      expect(gentle.title, 'Rajmachi is the gentler one');
    });

    test('differences are sentences, the biggest first', () {
      final found = differencesBetween(
        trekOf('brahmatal'),
        trekOf('goechala'),
        month: 1,
        height: metres,
      );
      expect(
        found.map((difference) => '$difference'),
        contains(asWritten('Goechala is 866 m higher, at 4,600 m.')),
      );
      for (var i = 1; i < found.length; i++) {
        expect(found[i].weight, lessThanOrEqualTo(found[i - 1].weight));
      }
    });

    test('the cheaper, lower, shorter one is marked', () {
      final rows = {
        for (final row in figuresOf(trekOf('goechala'), trekOf('rajmachi'), height: metres))
          row.label: row,
      };
      for (final label in ['Highest point', 'Length', 'On foot', 'Price, from']) {
        expect(rows[label]!.better, Side.b, reason: label);
        expect(rows[label]!.mark, isNotEmpty, reason: label);
      }
      expect(rows['Access']!.better, isNull);
    });

    test('a route drawn one way is walked both ways', () {
      final goechala = trekOf('goechala');
      final walk = walkOf(goechala);
      expect(walk.last.dx, goechala.distanceKm);
      expect(walk.last.dy, closeTo(goechala.waypoints.first.altitudeM, 1));
      expect(walkOf(trekOf('brahmatal')).last.dx, trekOf('brahmatal').routeKm);
    });

    test('the months they share, in words', () {
      expect(
        sharedSeason(trekOf('brahmatal'), trekOf('sandakphu')),
        'Both are at their best in Mar and Dec.',
      );
      expect(
        sharedSeason(trekOf('brahmatal'), trekOf('valley-of-flowers')),
        'No month is the best for both.',
      );
    });
  });

  test('every month that is a bad idea has a reason', () {
    for (final trek in catalogTreks) {
      for (final month in trek.avoidMonths) {
        expect(avoidReason(trek, month), endsWith('.'), reason: '${trek.id} $month');
      }
    }
  });

  test('a shut trek says so before anything else', () {
    final note = trekNote(trekOf('kedarkantha'), month: 1, going: DateTime(2027, 1, 20));
    expect(note.text, 'Restricted');
  });

  test('danger of avalanches is said before the next date', () {
    final trek = trekOf('brahmatal');
    final batch = Batch(
      id: 'b',
      trekId: trek.id,
      organiserId: 'u-meera',
      start: DateTime(2027, 1, 16),
      days: trek.days,
      capacity: 12,
      priceInr: 9000,
      meetingPoint: 'Kathgodam',
    );
    final dates = [(batch: batch, seats: 9)];
    expect(trekNote(trek, month: 1, dates: dates).text, 'Avalanche danger');
    expect(trekStatusLine(trek, month: 1, dates: dates), contains('avalanche danger'));
    expect(monthNote(trek, 1, dates)?.text, 'Avalanche danger');
    expect(trekNote(trekOf('rajmachi'), month: 1, dates: dates).text, 'Next 16 Jan');
  });

  test('a booking does not hide it, in the month they go', () {
    final trek = trekOf('brahmatal');
    final january = DateTime(2027, 1, 16), april = DateTime(2027, 4, 3);
    expect(trekNote(trek, month: 1, going: january).text, 'Avalanche danger');
    expect(trekStatusLine(trek, month: 1, going: january), contains('avalanche danger'));
    expect(trekNote(trek, month: 1, going: april).text, 'Going 3 Apr');
    expect(trekStatusLine(trek, month: 1, going: april), 'You leave on Sat, 3 Apr');
  });

  group('Explore', () {
    testWidgets('typing narrows it, and nothing found offers a way out that works', (tester) async {
      await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
      await tester.enterText(find.byType(TextField), 'kedarkanths');
      await letSettle(tester);
      await tester.tap(find.text('Show Kedarkantha'));
      await letSettle(tester);
      expect(find.bySemanticsLabel('1 trek'), findsOneWidget);
      expect(find.text('Kedarkantha'), findsWidgets);
    });

    testWidgets('filters that leave nothing can be let go of', (tester) async {
      await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
      await tester.tap(find.text('January').first);
      await tester.enterText(find.byType(TextField), 'valley of flowers');
      await letSettle(tester);
      expect(find.text('No trek has all of that'), findsOneWidget);
      await tester.tap(find.byType(SunButton));
      await letSettle(tester);
      expect(find.text('No trek has all of that'), findsNothing);
      expect(find.byType(StoneHeart), findsWidgets);
    });

    testWidgets('the sheet counts before it shows', (tester) async {
      await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
      await tester.tap(find.text('Filters'));
      await letSettle(tester);
      await tester.ensureVisible(find.text('2–3 days'));
      await tester.tap(find.text('2–3 days'));
      await letSettle(tester);
      final count = idsFor(const TrekQuery(stays: {StayBand.weekend})).length;
      await tester.tap(find.text('Show $count treks'));
      await letSettle(tester);
      expect(find.bySemanticsLabel('$count treks'), findsOneWidget);
    });

    testWidgets('the road folds into a map and back', (tester) async {
      await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
      await tester.enterText(find.byType(TextField), 'guru shikhar');
      await letSettle(tester);
      expect(find.byType(StoneHeart), findsOneWidget);
      await tester.tap(find.text('Map'));
      await letSettle(tester);
      expect(find.byType(MapLegend), findsOneWidget);
      await tester.tap(find.text('Stones'));
      await letSettle(tester);
      expect(find.byType(StoneHeart), findsOneWidget);
    });

    testWidgets('a pin raises its card, and the card opens the trek', (tester) async {
      await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore, still: true);
      await tester.tap(find.text('Map'));
      await letSettle(tester);
      expect(find.byType(TrekDeck), findsNothing);
      final map = tester.widget<IndiaMap>(find.byType(IndiaMap));
      map.onPin!(map.pins.firstWhere((pin) => pin.id == 'saddle-peak'));
      await letSettle(tester);
      expect(find.byType(TrekDeck), findsOneWidget);
      await tester.tap(
        find.descendant(of: find.byType(TrekDeck), matching: find.text('Saddle Peak')),
      );
      await letSettle(tester);
      expect(pushed, [Routes.trek('saddle-peak')]);
    });

    group('the row of cards under the map', () {
      final row = [
        for (final id in ['triund', 'brahmatal', 'kedarkantha', 'dzukou-valley']) trekOf(id),
      ];

      /// The row on its own, in step with whatever was picked last.
      Future<void Function(int)> deck(WidgetTester tester, List<String> picked) async {
        late StateSetter set;
        await pumpScreen(
          tester,
          Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return TrekDeck(
                    treks: row,
                    selected: picked.last,
                    month: 1,
                    onSelect: (id) => setState(() => picked.add(id)),
                  );
                },
              ),
            ),
          ),
        );
        return (i) => set(() => picked.add(row[i].id));
      }

      double page(WidgetTester tester) =>
          tester.widget<PageView>(find.byType(PageView)).controller!.page!;

      testWidgets('runs on to the second of two pins picked at once', (tester) async {
        final picked = ['triund'];
        final pick = await deck(tester, picked);
        pick(3);
        await frames(tester, 240);
        pick(1);
        await letSettle(tester, 2);
        expect(picked.skip(1), [row[3].id, row[1].id], reason: 'It passes cards, and picks none');
        expect(page(tester), 1);
      });

      testWidgets('stopped by a finger on its way, it is the card under it', (tester) async {
        final picked = ['triund'];
        final pick = await deck(tester, picked);
        pick(3);
        await frames(tester, 160);
        final there = tester.getCenter(find.byType(TrekDeck));
        final finger = await carry(tester, there, const Offset(-30, 0), ms: 96);
        await frames(tester, 200);
        await finger.up();
        await letSettle(tester, 2);
        expect(picked.last, row[page(tester).round()].id);
        expect(page(tester), page(tester).roundToDouble());
      });
    });

    for (final size in const [Size(1180, 820), Size(820, 1180)]) {
      testWidgets('a tablet of ${size.width} shows treks by name', (tester) async {
        await pumpScreen(tester, const ExploreScreen(), size: size, tab: Routes.explore);
        final screen = Offset.zero & size;
        final named = [
          for (final stone in tester.widgetList<TrekStone>(find.byType(TrekStone)))
            if (screen.contains(tester.getCenter(find.text(stone.trek.name)))) stone.trek.id,
        ];
        expect(named, hasLength(greaterThanOrEqualTo(size.width > size.height ? 3 : 8)));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a heart keeps a trek', (tester) async {
      final world = await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
      final first = tester.widget<StoneHeart>(find.byType(StoneHeart).first).trek.id;
      final before = world.read(savedTreksProvider).contains(first);
      await tester.tap(find.byType(StoneHeart).first);
      await tester.pump();
      expect(world.read(savedTreksProvider).contains(first), !before);
    });
  });

  group('Saved', () {
    testWidgets('letting one go can be undone', (tester) async {
      final world = await pumpScreen(tester, const SavedScreen());
      final before = world.read(savedTreksProvider);
      await tester.tap(find.byIcon(Icons.favorite_rounded).first);
      await letSettle(tester);
      expect(world.read(savedTreksProvider), hasLength(before.length - 1));
      await tester.tap(find.text('Undo'));
      await letSettle(tester);
      expect(world.read(savedTreksProvider), before);
    });

    testWidgets('two step forward and are compared; a third takes the place of the first', (
      tester,
    ) async {
      await pumpScreen(tester, const SavedScreen());
      await tester.tap(find.text('Compare two'));
      await letSettle(tester);
      expect(tester.widget<SunButton>(find.byType(SunButton)).onPressed, isNull);
      await tester.tap(find.text('Sandakphu'));
      await letSettle(tester);
      expect(find.text('Choose one more'), findsOneWidget);
      await tester.tap(find.text('Har Ki Dun'));
      await letSettle(tester);
      await tester.ensureVisible(find.text('Goechala'));
      await tester.tap(find.text('Goechala'));
      await letSettle(tester);
      expect(pushed, isEmpty, reason: 'choosing does not open a trek');
      await tester.tap(find.text('Compare these two'));
      await letSettle(tester);
      expect(pushed, [Routes.compare('har-ki-dun', 'goechala')]);
    });

    testWidgets('the last seats lead to booking them', (tester) async {
      final world = await pumpScreen(tester, const SavedScreen());
      world.read(savedTreksProvider.notifier).toggle('rajmachi');
      await letSettle(tester);
      final date = world.read(openDatesProvider('rajmachi')).first;
      expect(date.seats, lessThanOrEqualTo(fewSeats));
      await tester.tap(find.text('${Format.plural(date.seats, 'seat')} left on Rajmachi'));
      await letSettle(tester);
      expect(pushed, [Routes.book('rajmachi', batchId: date.batch.id)]);
    });

    testWidgets('empty leads to finding a trek', (tester) async {
      final world = await pumpScreen(tester, const SavedScreen());
      for (final id in world.read(savedTreksProvider)) {
        world.read(savedTreksProvider.notifier).toggle(id);
      }
      await letSettle(tester);
      expect(find.text('Nothing saved yet'), findsOneWidget);
      await tester.tap(find.text('Find a trek'));
      await letSettle(tester);
      expect(pushed, [Routes.explore]);
    });
  });

  group('Compare', () {
    testWidgets('both there: an answer, and sides that change', (tester) async {
      await pumpScreen(tester, const CompareScreen(a: 'kedarkantha', b: 'brahmatal'));
      expect(find.text('Only Brahmatal is open'), findsOneWidget);
      expect(find.textContaining('has avalanche danger this month'), findsOneWidget);
      // One of them is restricted, the other has the avalanche alert.
      expect(find.textContaining('Checked on 1 Jan 2027'), findsNWidgets(2));
      double x(String name) => tester.getCenter(find.text(name).first).dx;
      expect(x('Kedarkantha'), lessThan(x('Brahmatal')));
      // Twice in a hurry, then once more: the last one counts.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
        await tester.pump(const Duration(milliseconds: 90));
      }
      await letSettle(tester);
      expect(x('Kedarkantha'), greaterThan(x('Brahmatal')));
      expect(find.text('Only Brahmatal is open'), findsOneWidget);
    });

    testWidgets('one missing: the next tap completes it', (tester) async {
      await pumpScreen(tester, const CompareScreen(b: 'brahmatal'));
      expect(find.text('And beside Brahmatal?'), findsOneWidget);
      await tester.tap(find.text('Har Ki Dun'));
      await letSettle(tester);
      expect(find.byType(TwinProfile), findsOneWidget);
    });

    testWidgets('both missing, or gone: choose two', (tester) async {
      await pumpScreen(
        tester,
        const CompareScreen(a: 'gone', b: 'gone'),
        as: 'u-ishaan',
      );
      expect(find.text('Which two?'), findsOneWidget);
      await tester.tap(find.text('Brahmatal'));
      await letSettle(tester);
      expect(find.text('And beside Brahmatal?'), findsOneWidget);
    });

    testWidgets('the same trek twice is one trek', (tester) async {
      await pumpScreen(tester, const CompareScreen(a: 'brahmatal', b: 'brahmatal'));
      expect(find.text('And beside Brahmatal?'), findsOneWidget);
    });

    testWidgets('a name can be changed for another trek', (tester) async {
      await pumpScreen(tester, const CompareScreen(a: 'rajmachi', b: 'brahmatal'));
      await tester.tap(find.text('Rajmachi').first);
      await letSettle(tester);
      await tester.enterText(find.byType(TextField), 'sandakphu');
      await letSettle(tester);
      await tester.tap(find.text('Sandakphu').last);
      await letSettle(tester);
      expect(find.text('Rajmachi'), findsNothing);
      expect(find.text('Sandakphu'), findsWidgets);
    });
  });

  group('Home', () {
    testWidgets('before a trek: the days left, and the next thing to do', (tester) async {
      await pumpScreen(
        tester,
        const HomeScreen(),
        tab: Routes.home,
        overrides: [brahmatalFrom(DateTime(2027, 1, 17))],
      );
      expect(find.text('8 days to Brahmatal'), findsOneWidget);
      // The avalanche note stands above it.
      await tester.ensureVisible(find.byType(SunButton).first);
      await letSettle(tester);
      await tester.tap(find.byType(SunButton).first);
      await letSettle(tester);
      expect(pushed, [Routes.packing('brahmatal')]);
    });

    testWidgets('danger of avalanches on the booked trek comes first, and whole', (tester) async {
      await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
      final note = find.textContaining('Ask at the Lohajung check post before you go up');
      expect(find.text('Avalanche danger'), findsWidgets);
      expect(tester.widget<Text>(note).data, endsWith('30 December 2026.'));
      expect(tester.getTopLeft(note).dy, lessThan(tester.getTopLeft(find.byType(BeforeYouGo)).dy));
    });

    testWidgets('on the trail: the day comes first and opens the trail', (tester) async {
      await pumpScreen(
        tester,
        const HomeScreen(),
        tab: Routes.home,
        overrides: [brahmatalFrom(DateTime(2027, 1, 8))],
      );
      expect(find.text('Day 2 of 5'), findsOneWidget);
      expect(find.byType(BeforeYouGo), findsNothing);
      // In reach of a cold thumb, and not under the tabs.
      await tester.tap(find.text('Open the trail').hitTestable());
      await letSettle(tester);
      expect(pushed, [Routes.trail]);
    });

    testWidgets('after a trek: the way back into it', (tester) async {
      final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
      cancelTrips(world);
      expect(find.byType(JustBack), findsNothing);
      final log = world
          .read(journalProvider.notifier)
          .add(trekId: 'kalsubai', startedAt: DateTime(2027, 1, 8, 6));
      await letSettle(tester);
      await tester.tap(find.descendant(of: find.byType(JustBack), matching: find.text('Kalsubai')));
      await letSettle(tester);
      expect(pushed, [Routes.recap(log.id)]);
    });

    testWidgets('without a trip: finding one', (tester) async {
      final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
      cancelTrips(world);
      await letSettle(tester);
      expect(find.text('Where to next?'), findsOneWidget);
      await tester.tap(find.text('Find a trek'));
      await letSettle(tester);
      expect(pushed, [Routes.explore]);
    });

    group('just back', () {
      TrekLog log(
        DateTime start, {
        bool recorded = false,
        bool simulated = false,
        double startKm = 0,
        double km = 24,
        int highest = 3734,
      }) => TrekLog(
        id: 'l${start.day}',
        userId: 'u',
        trekId: 'brahmatal',
        startedAt: start,
        duration: const Duration(hours: 20),
        distanceKm: km,
        ascentM: 1400,
        maxAltitudeM: highest,
        viaLive: recorded,
        simulated: simulated,
        startKm: startKm,
      );
      Expedition? back(List<TrekLog> logs, DateTime today) =>
          justBackFrom(Passport.of('u', logs, catalogTreks), today);

      test('a trek is news for ten days after its last', () {
        final today = DateTime(2027, 1, 20);
        expect(back([log(DateTime(2027, 1, 6, 7))], today), isNotNull);
        expect(back([log(DateTime(2027, 1, 5, 7))], today), isNull);
      });

      test('nobody is back after the first day, nor from its top', () {
        final first = log(DateTime(2027, 1, 6, 7), recorded: true, km: 5, highest: 2900);
        final top = log(DateTime(2027, 1, 8, 7), recorded: true, startKm: 10, km: 6);
        expect(back([first], DateTime(2027, 1, 7)), isNull);
        expect(back([first, top], DateTime(2027, 1, 8, 18)), isNull);
        expect(back([first, top], DateTime(2027, 1, 10, 18))?.stampedBy, top);
      });

      test('a walk on the sofa does not hide the one before it', () {
        final real = log(DateTime(2027, 1, 4, 7));
        final sofa = log(DateTime(2027, 1, 9, 20), simulated: true);
        expect(back([sofa], DateTime(2027, 1, 10)), isNull);
        expect(back([real, sofa], DateTime(2027, 1, 10))?.stampedBy, real);
      });
    });

    test('whoever leaves in December hears of avalanches in November', () {
      Trip trip(DateTime start) => Trip(
        booking: Booking(
          id: 'b',
          code: 'TRK-00000',
          userId: 'u',
          trekId: 'brahmatal',
          batchId: 'ba',
          people: const [Participant(name: 'Me', age: 30, isSelf: true)],
          extras: const Extras(),
          fare: const Fare(base: 1, extras: 0, discount: 0, gst: 0),
          status: BookingStatus.confirmed,
          paidWith: 'UPI',
          createdAt: DateTime(2027),
        ),
        batch: Batch(
          id: 'ba',
          trekId: 'brahmatal',
          organiserId: 'o',
          start: start,
          days: 5,
          capacity: 10,
          priceInr: 1,
          meetingPoint: '',
        ),
        trek: trekOf('brahmatal'),
      );
      final today = DateTime(2027, 11, 28);
      expect(homeParts(trip(DateTime(2027, 12, 3)), today), contains(HomePart.access));
      expect(homeParts(trip(DateTime(2027, 11, 30)), today), isNot(contains(HomePart.access)));
    });

    testWidgets('a trip for friends is there without one of your own', (tester) async {
      final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
      cancelTrips(world);
      final date = world.read(openDatesProvider('rajmachi')).first;
      final booking = world
          .read(bookingsProvider.notifier)
          .book(
            batchId: date.batch.id,
            people: const [Participant(name: 'Tejas Deshmukh', age: 24, phone: '+91 98765 43210')],
          );
      await letSettle(tester);
      expect(find.text('Where to next?'), findsOneWidget);
      await tester.ensureVisible(find.text('Booked for others'));
      await letSettle(tester);
      expect(find.textContaining('in 7 days, for Tejas'), findsOneWidget);
      await tester.tap(find.textContaining('for Tejas'));
      await letSettle(tester);
      expect(pushed, [Routes.pass(booking.id)]);
    });

    testWidgets('the next group is not offered without its danger', (tester) async {
      final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
      cancelTrips(world);
      await letSettle(tester);
      final line = find.ancestor(of: find.text('Brahmatal'), matching: find.byType(DepartureRow));
      await tester.ensureVisible(line);
      expect(find.descendant(of: line, matching: find.text('Avalanche danger')), findsOneWidget);
    });

    testWidgets('counts the same as the page that gets them ready', (tester) async {
      final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
      final gear = world.read(packingListProvider('brahmatal'));
      for (final trek in catalogTreks) {
        final month = trek.bestMonths.first;
        final all = gearFor(trek, month);
        expect(PackPlan(all, Packing(packed: mustBring(all))).ready, isTrue, reason: trek.name);
        for (final needed in mustBring(all)) {
          expect(PackPlan(all, Packing(packed: mustBring(all)..remove(needed))).ready, isFalse);
        }
      }
      for (final id in mustBring(
        gear,
      ).difference(world.read(packingProvider('brahmatal')).packed)) {
        world.read(packingProvider('brahmatal').notifier).toggle(id);
      }
      await letSettle(tester);
      expect(find.textContaining('more thing'), findsNothing);
      expect(find.text('Sort your permits'), findsOneWidget);
    });
  });

  testWidgets('the dial can be turned with buttons, month by month', (tester) async {
    await pumpScreen(tester, const SeasonDialScreen());
    expect(find.text('Best in January'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
    await letSettle(tester);
    expect(find.text('Best in February'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
      await letSettle(tester);
    }
    expect(find.text('Best in December'), findsOneWidget);
  });

  testWidgets('once the dial has gone, the month and its arrows stay above what scrolls', (
    tester,
  ) async {
    await pumpScreen(tester, const SeasonDialScreen());
    Finder inBar(Finder what) => find.descendant(of: find.byType(SeasonBar), matching: what);
    expect(inBar(find.byIcon(Icons.chevron_right_rounded)).hitTestable(), findsNothing);

    // From below the wheel, which turns under a finger.
    await tester.dragFrom(const Offset(195, 640), const Offset(0, -600));
    await letSettle(tester, 1);
    expect(inBar(find.text('January')).hitTestable(), findsOne);
    final bar = tester.getRect(find.byType(SeasonBar));
    for (final arrow in [Icons.chevron_left_rounded, Icons.chevron_right_rounded]) {
      expect(bar.contains(tester.getCenter(inBar(find.byIcon(arrow)))), isTrue);
    }
    await tester.tap(inBar(find.byIcon(Icons.chevron_right_rounded)));
    await letSettle(tester, 3);
    expect(inBar(find.text('February')), findsOne);
    expect(find.text('Best in February'), findsOne);
  });

  testWidgets('the two heights of a comparison keep the other line off their digits', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: TwinProfile(a: trekOf('sandakphu'), b: trekOf('brahmatal')),
      ),
    );
    await letSettle(tester, 3);
    // Two ends of the scale, and two heights with a halo each.
    expect(
      find.descendant(of: find.byType(TwinProfile), matching: find.byType(CustomPaint)).first,
      paintsExactlyCountTimes(#drawParagraph, 6),
    );
  });

  group('opens for everyone', () {
    final screens = <String, Widget Function()>{
      'Explore': () => const ExploreScreen(),
      'Season dial': () => const SeasonDialScreen(),
      'Saved': () => const SavedScreen(),
      'Compare': () =>
          const CompareScreen(a: 'double-decker-root-bridge', b: 'kashmir-great-lakes'),
      'Compare, empty': () => const CompareScreen(),
      'Home': () => const HomeScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      for (final who in ['u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir', null]) {
        // Only a member has this home.
        if (name == 'Home' && who != 'u-ananya') continue;
        testWidgets('$name as ${who ?? 'a guest'}, on a small phone in the dark', (tester) async {
          await pumpScreen(
            tester,
            screen(),
            as: who,
            dark: true,
            still: true,
            size: const Size(320, 640),
            textScale: 1.6,
          );
          for (var i = 0; i < 8; i++) {
            await tester.dragFrom(const Offset(24, 500), const Offset(0, -380));
            await letSettle(tester, 1);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
