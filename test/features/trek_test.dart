import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/weather_verdict.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/util/format.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/guard.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/reviews.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/trail_reports.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/weather/trek_window.dart';
import 'package:trekperience/data/weather/weather.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trek/dock_plan.dart';
import 'package:trekperience/features/trek/hour_ribbon.dart';
import 'package:trekperience/features/trek/route_land.dart';
import 'package:trekperience/features/trek/route_map_screen.dart';
import 'package:trekperience/features/trek/route_painter.dart';
import 'package:trekperience/features/trek/route_profile.dart';
import 'package:trekperience/features/trek/route_sketch.dart';
import 'package:trekperience/features/trek/sun_clock.dart';
import 'package:trekperience/features/trek/sun_scene.dart';
import 'package:trekperience/features/trek/trek_detail_screen.dart';
import 'package:trekperience/features/trek/trek_dock.dart';
import 'package:trekperience/features/trek/walk_plan.dart';
import 'package:trekperience/features/trek/weather_screen.dart';
import 'package:trekperience/features/trek/weather_words.dart';

import '../support/app.dart';

const _explorer = 'u-ishaan', _member = 'u-ananya', _leader = 'u-stanzin';
const _organiser = 'u-meera', _admin = 'u-kabir';
const _small = Size(320, 640);

Trek _trek(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

Finder get _page =>
    find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;

/// Scrolls until [target] is in reach of a thumb, above the dock.
Future<void> _reach(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 240, scrollable: _page, maxScrolls: 80);
  await letSettle(tester, 1);
  await Scrollable.ensureVisible(tester.element(target.first), alignment: .5);
  await letSettle(tester, 1);
}

WeatherDay _day(
  int day, {
  WeatherKind kind = WeatherKind.clear,
  double low = -4,
  double high = 6,
  double? snowCm,
}) => WeatherDay(
  date: DateTime(2027, 1, day),
  kind: kind,
  minC: low,
  maxC: high,
  rainPct: 10,
  windKmh: 8,
  uv: 5,
  sunrise: DateTime(2027, 1, day, 7, 2),
  sunset: DateTime(2027, 1, day, 17, 31),
  snowCm: snowCm,
);

WeatherReport _forecast({DateTime? fetchedAt}) {
  final days = [
    _day(9),
    _day(10),
    _day(11, kind: WeatherKind.snow, low: -12, high: -5, snowCm: 20),
    for (var day = 12; day <= 15; day++) _day(day),
  ];
  return WeatherReport(
    now: days.first.at(testNow),
    days: days,
    source: WeatherSource.live,
    fetchedAt: fetchedAt ?? testNow.subtract(const Duration(minutes: 10)),
  );
}

Override _live(String id) => weatherProvider(id).overrideWith((ref) async => _forecast());

void main() {
  setUpAll(loadFonts);

  group('the button at the foot', () {
    DockPlan plan({
      AppUser? me,
      Trek? trek,
      bool manages = false,
      bool bookingOpen = true,
      int seats = 4,
      bool dates = true,
      Batch? mine,
    }) {
      final on = trek ?? _trek('goechala');
      final batch = Batch(
        id: 'b',
        trekId: on.id,
        organiserId: _organiser,
        leaderId: _leader,
        start: DateTime(2027, 4, 3),
        days: 10,
        meetingPoint: 'Yuksom',
        capacity: 12,
        priceInr: 21000,
      );
      return DockPlan.of(
        trek: on,
        me: me,
        manages: manages,
        bookingOpen: bookingOpen,
        onSale: [if (dates) (batch: batch, seats: seats)],
        month: 1,
        mine: mine,
      );
    }

    test('a closed trek sells nothing to anybody', () {
      final shut = plan(trek: _trek('kashmir-great-lakes'));
      expect(shut.action, DockAction.none);
      expect(shut.reason, contains('closed'));
      expect(shut.priceInr, isNull);
    });

    test('says why there is no button', () {
      expect(plan(dates: false).reason, contains('season opens in'));
      expect(plan(seats: 0).reason, 'Every date is full right now.');
      expect(plan(bookingOpen: false).reason, contains('paused'));
      expect(plan(dates: false, trek: _trek('kedarkantha')).reason, contains('restricted'));
    });

    test('offers a guest to sign in and an organiser their dates', () {
      expect(plan().action, DockAction.signIn);
      expect(plan(manages: true).action, DockAction.manageDates);
      expect(plan().priceInr, 21000);
    });

    for (final (who, label) in [
      (null, DockAction.signIn),
      (_explorer, DockAction.getTrailReady),
      (_member, DockAction.chooseDate),
      (_leader, DockAction.chooseDate),
      (_admin, DockAction.none),
    ]) {
      testWidgets('on the page for ${who ?? 'a guest'}', (tester) async {
        // A trek with seats to sell that none of them is already going on.
        final read = await pumpScreen(tester, const SizedBox(), as: who);
        final trek = catalogTreks.firstWhere(
          (trek) =>
              read
                  .read(openBatchesForProvider(trek.id))
                  .any((batch) => read.read(seatsLeftProvider(batch.id)) > 0) &&
              read
                  .read(batchesProvider)
                  .where((batch) => batch.trekId == trek.id)
                  .every((batch) => batch.leaderId != _leader),
        );
        await pumpScreen(tester, TrekDetailScreen(trekId: trek.id), as: who);
        final dock = find.byType(TrekDock);
        if (label == DockAction.none) {
          expect(
            find.descendant(
              of: dock,
              matching: find.text('Members and trek leaders can book this.'),
            ),
            findsOneWidget,
          );
          return;
        }
        final button = find.descendant(of: dock, matching: find.text(label.label));
        expect(button, findsOneWidget);
        await tester.tap(button);
        await letSettle(tester, 1);
        expect(pushed.single, switch (label) {
          DockAction.signIn => Routes.signIn,
          DockAction.getTrailReady => Routes.trailReadyFor(trek.id),
          _ => Routes.book(trek.id),
        });
      });
    }

    testWidgets('a closed trek says so and has no button', (tester) async {
      await pumpScreen(tester, const TrekDetailScreen(trekId: 'kashmir-great-lakes'), as: _member);
      expect(find.textContaining('This trek is closed for now'), findsOneWidget);
      for (final action in DockAction.values.where((action) => action != DockAction.none)) {
        expect(find.text(action.label), findsNothing);
      }
    });
  });

  group('the sun', () {
    final clock = SunClock.of(_trek('goechala'), DateTime(2027, 1, 9));

    test('turns a watch into a painted hour and back', () {
      for (var hour = 0.0; hour < 24; hour += .5) {
        expect(clock.clockAt(clock.painted(hour)), closeTo(hour, .001));
      }
      expect(clock.label(clock.rise), startsWith('Sunrise'));
      expect(clock.label(13), '1:00 pm');
    });

    testWidgets('moves with a finger, tells the hour and goes home', (tester) async {
      await pumpScreen(tester, const TrekDetailScreen(trekId: 'goechala'), as: _member);
      await letSettle(tester);
      String hour() => tester.widget<SunScene>(find.byType(SunScene)).time.label;
      expect(hour(), '7:40 am');

      final scene = tester.getRect(find.byType(SunScene));
      final finger = await tester.startGesture(Offset(scene.left + 120, scene.top + 190));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final moved = hour();
      expect(moved, isNot('7:40 am'));
      await finger.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(hour(), moved, reason: 'it waits a little before it goes home');
      await letSettle(tester, 6);
      expect(hour(), '7:40 am');
    });
  });

  group('word from the trail', () {
    testWidgets('can be confirmed once', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _member);
      final report = read
          .read(trailReportsProvider)
          .firstWhere(
            (report) => report.authorId != _member && !report.confirmedBy.contains(_member),
          );
      final page = await pumpScreen(tester, TrekDetailScreen(trekId: report.trekId), as: _member);
      await _reach(tester, find.text('Still true'));
      await tester.tap(find.text('Still true').first);
      await letSettle(tester, 1);
      expect(find.text('You agree'), findsOneWidget);
      expect(
        page.read(trailReportsForProvider(report.trekId)).first.confirmedBy,
        contains(_member),
      );
    });

    testWidgets('is only for reading as an explorer', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _explorer);
      final mayReport = read.read(guardProvider).can(Permission.reportTrail);
      final trekId = read.read(trailReportsProvider).first.trekId;
      await pumpScreen(tester, TrekDetailScreen(trekId: trekId), as: _explorer);
      await _reach(tester, find.text('From the trail'));
      expect(find.text('Still true').evaluate().isNotEmpty, mayReport);
    });
  });

  group('a review', () {
    testWidgets('needs the walk first', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _member);
      final walked = {for (final stamp in read.read(passportProvider).stamps) stamp.trekId};
      final trek = catalogTreks.firstWhere((trek) => !walked.contains(trek.id));
      await pumpScreen(tester, TrekDetailScreen(trekId: trek.id), as: _member);
      await _reach(tester, find.text('You can write one when you have walked it.'));
      expect(find.text('Write a review'), findsNothing);
    });

    testWidgets('goes up after it', (tester) async {
      final read = await pumpScreen(tester, const SizedBox(), as: _member);
      final reviewed = {
        for (final review in read.read(reviewsProvider))
          if (review.authorId == _member) review.trekId,
      };
      final stamp = read
          .read(passportProvider)
          .stamps
          .firstWhere((stamp) => !reviewed.contains(stamp.trekId));
      final page = await pumpScreen(tester, TrekDetailScreen(trekId: stamp.trekId), as: _member);
      await _reach(tester, find.text('After the walk'));
      await tester.tap(find.text('Write a review'));
      await letSettle(tester, 1);
      await tester.tap(find.bySemanticsLabel('4 stars'));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'Start early, the last hour is long.');
      await tester.pump();
      await tester.tap(find.text('Post review'));
      await letSettle(tester, 1);
      final mine = page
          .read(reviewsForProvider(stamp.trekId))
          .singleWhere((review) => review.authorId == _member);
      expect(mine.rating, 4);
    });
  });

  group('the sketch of a route', () {
    test('keeps to the real distances and heights on every trek', () {
      for (final trek in catalogTreks) {
        final plan = WalkPlan.of(trek);
        if (plan.stops.length < 2) continue;
        final sketch = RouteSketch(plan, seed: trek.scene.seed);
        expect(sketch.placeOf, hasLength(plan.stops.length), reason: trek.id);
        for (final (i, stop) in plan.stops.indexed) {
          final place = sketch.places[sketch.placeOf[i]];
          // A camp beside its lake shares one stone with it.
          expect(place.stop.altitudeM, closeTo(stop.altitudeM, 100), reason: trek.id);
          expect((sketch.at(stop.km) - place.at).distance, lessThan(2), reason: trek.id);
          expect(sketch.bounds.contains(place.at), isTrue, reason: trek.id);
        }
        expect(sketch.kms, [...sketch.kms]..sort(), reason: trek.id);
      }
    });

    test('raises the land to the trail', () {
      for (final id in ['goechala', 'double-decker-root-bridge', 'kalsubai']) {
        final trek = _trek(id);
        final sketch = RouteSketch(WalkPlan.of(trek), seed: trek.scene.seed);
        final land = RouteLand(sketch, trek);
        final span = trek.high.altitudeM - trek.waypoints.map((w) => w.altitudeM).reduce(_least);
        for (final place in sketch.places) {
          expect(
            land.heightAt(place.at),
            closeTo(place.stop.altitudeM, 40 + span * .15),
            reason: '$id, ${place.stop.name}',
          );
        }
      }
    });

    test('knows where there will be water before the land is there', () {
      for (final trek in catalogTreks) {
        final plan = WalkPlan.of(trek);
        if (plan.stops.length < 2) continue;
        final sketch = RouteSketch(plan, seed: trek.scene.seed);
        final land = RouteLand(sketch, trek);
        expect(
          sketch.places.any(RouteLand.isWet),
          land.lakes.isNotEmpty || land.streams.isNotEmpty,
          reason: trek.id,
        );
      }
    });

    test('knows which treks have a sea', () {
      RouteLand land(String id) {
        final trek = _trek(id);
        return RouteLand(RouteSketch(WalkPlan.of(trek), seed: trek.scene.seed), trek);
      }

      expect(land('gokarna-coast').sea, isNot(0));
      expect(land('goechala').sea, 0);
    });
  });

  group('the route map', () {
    testWidgets('is walked from stone to stone and by hand', (tester) async {
      await pumpScreen(tester, const RouteMapScreen(trekId: 'goechala'), as: _member);
      expect(find.text('A sketch for planning. Do not navigate with it.'), findsOneWidget);
      final plan = WalkPlan.of(_trek('goechala'));
      String leg(int i) => '${plan.stops[i].name} to ${plan.stops[i + 1].name}';
      // A second copy keeps room for the longest names.
      expect(find.text(leg(0)).hitTestable(), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Walk on to the next stone'));
      await letSettle(tester);
      expect(find.text(leg(1)).hitTestable(), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Walk back to the last stone'));
      await letSettle(tester);
      expect(find.text(leg(0)).hitTestable(), findsOneWidget);

      final hill = tester.getRect(find.byType(RouteProfile));
      await tester.dragFrom(Offset(hill.left + 30, hill.bottom - 20), Offset(hill.width - 50, 0));
      await letSettle(tester);
      expect(find.text(leg(plan.stops.length - 2)).hitTestable(), findsOneWidget);
    });

    testWidgets('comes in on bare paper, and the land after it', (tester) async {
      final open = ValueNotifier(false);
      addTearDown(open.dispose);
      await pumpScreen(
        tester,
        ValueListenableBuilder(
          valueListenable: open,
          builder: (_, now, _) => now ? const RouteMapScreen(trekId: 'goechala') : const SizedBox(),
        ),
      );
      RoutePainter map() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<RoutePainter>()
          .single;
      open.value = true;
      await tester.pump();
      expect(map().sheet, isNull);
      await letSettle(tester, 3);
      expect(map().sheet, isNotNull);
      expect(map().drawn.value, 1);
    });

    testWidgets('has the land at once where nothing may move', (tester) async {
      await pumpScreen(tester, const RouteMapScreen(trekId: 'goechala'), still: true);
      final paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint));
      expect(
        paints.map((paint) => paint.painter).whereType<RoutePainter>().single.sheet,
        isNotNull,
      );
    });

    testWidgets('shows all of it and comes back', (tester) async {
      await pumpScreen(tester, const RouteMapScreen(trekId: 'gokarna-coast'));
      await letSettle(tester);
      await tester.tap(find.bySemanticsLabel('See the whole route'));
      await letSettle(tester);
      await tester.tap(find.bySemanticsLabel('Back to the walker'));
      await letSettle(tester);
      expect(find.bySemanticsLabel('See the whole route'), findsOneWidget);
    });

    testWidgets('leaves out camps where nobody sleeps, and water on request', (tester) async {
      await pumpScreen(tester, const RouteMapScreen(trekId: 'double-decker-root-bridge'));
      await letSettle(tester);
      expect(find.bySemanticsLabel('Camps on the map'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Water on the map'));
      await letSettle(tester, 1);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });

    testWidgets('says so when nobody has written the route down', (tester) async {
      final trek = _trek('goechala').copyWith(waypoints: const []);
      await pumpScreen(
        tester,
        RouteMapScreen(trekId: trek.id),
        size: _small,
        textScale: 1.6,
        overrides: [trekByIdProvider(trek.id).overrideWithValue(trek)],
      );
      expect(find.byType(RouteProfile), findsNothing);
      expect(find.byType(EmptyState), findsOneWidget);
    });

    testWidgets('puts a closed trail above the map', (tester) async {
      await pumpScreen(tester, const RouteMapScreen(trekId: 'kashmir-great-lakes'));
      expect(find.textContaining('Closed for now. Checked on'), findsOneWidget);
    });
  });

  group('the weather', () {
    test('never says go on a trail that is shut, nor in a month to stay away', () {
      final report = _forecast();
      final month = report.today.date.month;
      for (final trek in catalogTreks) {
        final (:words, :verdict) = verdictInWords(report, trek, trekWindow(report, trek));
        if (trek.access == Access.closed || trek.access == Access.restricted) {
          expect(words, 'Fair weather', reason: trek.id);
          expect(verdict, Verdict.good, reason: trek.id);
        } else if (trek.avoidMonths.contains(month)) {
          expect(words, 'Better not', reason: trek.id);
        } else if (avalancheAlert(trek, month)) {
          expect(words, 'Fair weather', reason: trek.id);
        } else {
          expect(words, trek.isInSeason(month) ? 'Good to go' : 'Go with care', reason: trek.id);
        }
      }
    });

    testWidgets('says no “good” under a warning of avalanches or a trail that is shut', (
      tester,
    ) async {
      for (final id in ['brahmatal', 'kedarkantha']) {
        for (final overrides in [
          <Override>[],
          [_live(id)],
        ]) {
          await pumpScreen(tester, WeatherScreen(trekId: id), overrides: overrides);
          expect(find.textContaining(RegExp('Avalanche danger|Restricted')), findsOneWidget);
          expect(find.textContaining(RegExp('[Gg]ood')), findsNothing, reason: id);
        }
      }
    });

    testWidgets('the morning after, the trek page speaks of today', (tester) async {
      final old = _forecast(fetchedAt: testNow.subtract(const Duration(hours: 20)));
      final report = WeatherReport(
        now: old.now,
        days: [
          _day(8, kind: WeatherKind.snow, low: -12, high: -5, snowCm: 20),
          ...old.days,
        ],
        source: old.source,
        fetchedAt: old.fetchedAt,
      );
      await pumpScreen(
        tester,
        const TrekDetailScreen(trekId: 'guru-shikhar'),
        overrides: [weatherProvider('guru-shikhar').overrideWith((ref) async => report)],
      );
      await _reach(tester, find.textContaining('Open-Meteo, '));
      expect(find.textContaining('new snow'), findsNothing);
    });

    test('calls rain rain and snow snow', () {
      expect(fallInWords(_day(11, kind: WeatherKind.snow, snowCm: 20)), 'Snow 10%, 20 cm');
      expect(fallInWords(_day(11)), 'Rain 10%');
      expect(fallInWords(_day(11, high: -2)), 'Snow 10%');
      expect(Format.degrees(-.2), '0°');
      expect(Format.degrees(-6), '−6°');
    });

    testWidgets('a forecast shows its source, its week and the day that is picked', (tester) async {
      await pumpScreen(
        tester,
        const WeatherScreen(trekId: 'guru-shikhar'),
        as: _member,
        overrides: [_live('guru-shikhar')],
      );
      expect(find.text('Good to go'), findsOneWidget);
      expect(find.textContaining('Open-Meteo, 10 min'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Mon, 11 Jan, Snow'));
      await letSettle(tester);
      expect(find.text('Better not'), findsOneWidget);
      expect(find.textContaining('20 cm of new snow'), findsOneWidget);
      expect(tester.widget<SunScene>(find.byType(SunScene)).scene.air, WeatherKind.snow.air);

      // From the table below, the scene comes back into view.
      await _reach(tester, find.text('The next seven days'));
      await tester.tap(find.text('Tomorrow'));
      await letSettle(tester);
      expect(find.text('Good to go').hitTestable(), findsOneWidget);
    });

    testWidgets('sliding through the hours moves the sun', (tester) async {
      await pumpScreen(
        tester,
        const WeatherScreen(trekId: 'goechala'),
        overrides: [_live('goechala')],
      );
      await letSettle(tester);
      await _reach(tester, find.byType(HourRibbon));
      final ribbon = tester.getRect(find.byType(HourRibbon));
      await tester.tapAt(Offset(ribbon.left + ribbon.width * 14 / 23.98, ribbon.center.dy));
      await letSettle(tester);
      expect(find.textContaining('2:0'), findsWidgets);
      expect(
        tester.widget<HourRibbon>(find.byType(HourRibbon)).time.clock,
        closeTo(14, .1),
        reason: 'it stays where it was put',
      );
    });

    testWidgets('without a forecast it is one typical day, and says so', (tester) async {
      await pumpScreen(tester, const WeatherScreen(trekId: 'goechala'), as: _member);
      expect(find.textContaining('Typical for January. Not a forecast.'), findsOneWidget);
      expect(find.text('Good to go'), findsNothing);
      expect(find.text('The next seven days'), findsNothing);
      await tester.tap(find.text('Try for a forecast'));
      await letSettle(tester, 1);
      expect(find.textContaining('No forecast came through'), findsOneWidget);
      await letSettle(tester, 6);
    });

    testWidgets('live weather that is switched off can be switched on', (tester) async {
      final read = await pumpScreen(tester, const WeatherScreen(trekId: 'goechala'));
      read.read(settingsProvider.notifier).change((s) => s.copyWith(liveWeather: false));
      await letSettle(tester);
      expect(find.textContaining('Live weather is off.'), findsOneWidget);
      await tester.tap(find.text('Turn it on'));
      await letSettle(tester, 1);
      expect(pushed.single, Routes.settings);
    });

    testWidgets('a failure can be asked again', (tester) async {
      var fails = true;
      await pumpScreen(
        tester,
        const WeatherScreen(trekId: 'goechala'),
        overrides: [
          weatherProvider('goechala').overrideWith(
            (ref) async => fails ? throw StateError('down') : _forecast(fetchedAt: testNow),
          ),
        ],
      );
      expect(find.text('No weather just now'), findsOneWidget);
      fails = false;
      await tester.tap(find.text('Ask again'));
      await letSettle(tester);
      expect(find.text('Better not'), findsOneWidget, reason: 'nobody climbs there in January');
    });

    testWidgets('waits in words', (tester) async {
      final never = Completer<WeatherReport?>();
      await pumpScreen(
        tester,
        const WeatherScreen(trekId: 'goechala'),
        overrides: [weatherProvider('goechala').overrideWith((ref) => never.future)],
      );
      expect(find.text('Asking for the forecast'), findsOneWidget);
    });
  });

  group('every screen builds', () {
    for (final who in [null, _explorer, _member, _leader, _organiser, _admin]) {
      testWidgets('for ${who ?? 'a guest'}, by day, dark and small', (tester) async {
        for (final (dark, still, size, scale) in [
          (false, false, const Size(390, 844), 1.0),
          (true, false, const Size(360, 720), 1.0),
          (false, true, _small, 1.6),
        ]) {
          for (final screen in const [
            TrekDetailScreen(trekId: 'harihar-fort'),
            RouteMapScreen(trekId: 'harihar-fort'),
            WeatherScreen(trekId: 'harihar-fort'),
          ]) {
            await pumpScreen(
              tester,
              screen,
              as: who,
              dark: dark,
              still: still,
              size: size,
              textScale: scale,
            );
            expect(tester.takeException(), isNull, reason: '$screen, dark $dark, $size');
          }
        }
      });
    }

    testWidgets('and says so when there is no such trek', (tester) async {
      for (final screen in const [
        TrekDetailScreen(trekId: 'nowhere'),
        RouteMapScreen(trekId: 'nowhere'),
        WeatherScreen(trekId: 'nowhere'),
      ]) {
        await pumpScreen(tester, screen, size: _small, textScale: 1.6);
        expect(find.byType(NoSuchTrek), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}

int _least(int a, int b) => a < b ? a : b;
