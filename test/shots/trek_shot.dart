import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/weather/weather.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/features/trek/hour_ribbon.dart';
import 'package:trekperience/features/trek/route_map_screen.dart';
import 'package:trekperience/features/trek/route_profile.dart';
import 'package:trekperience/features/trek/trek_detail_screen.dart';
import 'package:trekperience/features/trek/weather_screen.dart';

import '../support/app.dart';

const _small = Size(320, 640);

/// Scrolls the way a thumb does, in many small steps, so that whatever waits
/// for its turn to appear gets it.
Future<void> scroll(WidgetTester tester, double by) async {
  final finger = await tester.startGesture(tester.getCenter(find.byType(CustomScrollView)));
  await finger.moveBy(const Offset(0, -20));
  for (var moved = 0.0; moved < by; moved += 20) {
    await finger.moveBy(const Offset(0, -20));
    await tester.pump(const Duration(milliseconds: 16));
  }
  // Held still before letting go, so that the page does not fling.
  await tester.pump(const Duration(milliseconds: 200));
  await finger.up();
  await letSettle(tester);
}

/// Puts the walker at a [share] of the route.
Future<void> walk(WidgetTester tester, double share) async {
  final hill = tester.getRect(find.byType(RouteProfile));
  await tester.tapAt(Offset(hill.left + 26 + (hill.width - 52) * share, hill.bottom - 20));
  await letSettle(tester);
}

/// Seven very different days at a high pass.
final _week = [
  for (final (i, (kind, low, high, rain, wind, gust, mm, cm)) in const [
    (WeatherKind.clear, -14.0, -3.0, 5, 14.0, 24.0, 0.0, 0.0),
    (WeatherKind.partly, -12.0, -2.0, 15, 18.0, 38.0, 0.0, 0.0),
    (WeatherKind.snow, -11.0, -6.0, 90, 30.0, 58.0, 12.0, 14.0),
    (WeatherKind.thunder, -7.0, 1.0, 80, 28.0, 70.0, 20.0, 0.0),
    (WeatherKind.rain, -3.0, 3.0, 70, 12.0, 20.0, 18.0, 0.0),
    (WeatherKind.fog, -4.0, 2.0, 30, 6.0, 9.0, 0.0, 0.0),
    (WeatherKind.clear, -9.0, 4.0, 0, 9.0, 15.0, 0.0, 0.0),
  ].indexed)
    WeatherDay(
      date: DateTime(2027, 1, 9 + i),
      kind: kind,
      minC: low,
      maxC: high,
      rainPct: rain,
      windKmh: wind,
      gustKmh: gust,
      rainMm: mm,
      snowCm: cm,
      uv: 5,
      sunrise: DateTime(2027, 1, 9 + i, 7, 2),
      sunset: DateTime(2027, 1, 9 + i, 17, 31),
    ),
];

Override _live(String id) => weatherProvider(id).overrideWith(
  (ref) async => WeatherReport(
    now: _week.first.at(testNow),
    days: _week,
    source: WeatherSource.live,
    fetchedAt: testNow.subtract(const Duration(minutes: 10)),
  ),
);

void main() {
  setUpAll(loadFonts);

  for (final (name, id, dark, live) in [
    ('live', 'goechala', false, true),
    ('dark', 'goechala', true, true),
    ('season', 'goechala', false, false),
    ('closed', 'kashmir-great-lakes', false, true),
    ('small', 'kedarkantha', false, true),
    ('coast', 'gokarna-coast', false, false),
  ]) {
    testWidgets('weather $name', (tester) async {
      final small = name == 'small';
      await pumpScreen(
        tester,
        WeatherScreen(trekId: id),
        dark: dark,
        size: small ? _small : const Size(390, 844),
        textScale: small ? 1.6 : 1,
        still: small,
        overrides: [if (live) _live(id)],
      );
      await letSettle(tester);
      await shoot(tester, 'trek_weather_${name}_0');
      for (var i = 1; i < (small ? 7 : 4); i++) {
        await scroll(tester, small ? 400 : 500);
        await shoot(tester, 'trek_weather_${name}_$i');
      }
    });
  }

  testWidgets('weather days', (tester) async {
    await pumpScreen(
      tester,
      const WeatherScreen(trekId: 'goechala'),
      overrides: [_live('goechala')],
    );
    await letSettle(tester);
    await tester.tap(find.bySemanticsLabel('Mon, 11 Jan, Snow'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 350));
    await shoot(tester, 'trek_weather_days_0');
    await letSettle(tester);
    await shoot(tester, 'trek_weather_days_1');
    final ribbon = tester.getRect(find.byType(HourRibbon));
    await tester.tapAt(Offset(ribbon.left + ribbon.width * .74, ribbon.center.dy));
    await letSettle(tester);
    await shoot(tester, 'trek_weather_days_2');
    await tester.tapAt(Offset(ribbon.left + ribbon.width * .04, ribbon.center.dy));
    await letSettle(tester);
    await shoot(tester, 'trek_weather_days_3');
  });

  testWidgets('weather nothing', (tester) async {
    await pumpScreen(
      tester,
      const WeatherScreen(trekId: 'goechala'),
      overrides: [weatherProvider('goechala').overrideWith((ref) => throw StateError('down'))],
    );
    await shoot(tester, 'trek_weather_none_0');
  });

  testWidgets('weather asking', (tester) async {
    await pumpScreen(
      tester,
      const WeatherScreen(trekId: 'goechala'),
      overrides: [
        weatherProvider('goechala').overrideWith((ref) => Completer<WeatherReport?>().future),
      ],
    );
    await shoot(tester, 'trek_weather_none_1');
  });

  for (final (name, id, who, dark) in [
    ('day', 'goechala', 'u-ananya', false),
    ('dark', 'brahmatal', 'u-ishaan', true),
    ('small1', 'goechala', 'u-ananya', false),
    ('small2', 'double-decker-root-bridge', 'u-ishaan', true),
  ]) {
    testWidgets('page $name', (tester) async {
      final isSmall = name.startsWith('small');
      await pumpScreen(
        tester,
        TrekDetailScreen(trekId: id),
        as: who,
        dark: dark,
        size: isSmall ? _small : const Size(390, 844),
        textScale: isSmall ? 1.6 : 1,
      );
      await letSettle(tester);
      await shoot(tester, 'trek_${name}_00');
      for (var i = 1; i < (isSmall ? 24 : 15); i++) {
        await scroll(tester, isSmall ? 340 : 560);
        await shoot(tester, 'trek_${name}_${'$i'.padLeft(2, '0')}');
      }
    });
  }

  testWidgets('sun', (tester) async {
    await pumpScreen(
      tester,
      const TrekDetailScreen(trekId: 'goechala'),
      as: 'u-ananya',
      now: DateTime(2027, 1, 9, 6, 50),
    );
    await letSettle(tester, 3);
    await shoot(tester, 'trek_sun_0');
    final finger = await tester.startGesture(const Offset(110, 230));
    for (var i = 1; i <= 3; i++) {
      for (var step = 0; step < 10; step++) {
        await finger.moveBy(const Offset(11, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 300));
      await shoot(tester, 'trek_sun_$i');
    }
    await finger.up();
    await pumpScreen(
      tester,
      const TrekDetailScreen(trekId: 'goechala'),
      as: 'u-ananya',
      now: DateTime(2027, 1, 9, 21, 10),
      still: true,
    );
    await shoot(tester, 'trek_sun_4');
  });

  testWidgets('nowhere', (tester) async {
    await pumpScreen(tester, const WeatherScreen(trekId: 'nowhere'));
    await shoot(tester, 'trek_nowhere_0');
    final trek = catalogTreks.first.copyWith(waypoints: const []);
    await pumpScreen(
      tester,
      RouteMapScreen(trekId: trek.id),
      dark: true,
      overrides: [trekByIdProvider(trek.id).overrideWithValue(trek)],
    );
    await shoot(tester, 'trek_nowhere_1');
  });

  testWidgets('route opening', (tester) async {
    final open = ValueNotifier(false);
    addTearDown(open.dispose);
    await pumpScreen(
      tester,
      ValueListenableBuilder(
        valueListenable: open,
        builder: (_, now, _) => now ? const RouteMapScreen(trekId: 'goechala') : const SizedBox(),
      ),
    );
    open.value = true;
    for (final (i, ms) in [400, 700, 800, 500, 400, 600].indexed) {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shoot(tester, 'trek_route_open_$i');
    }
    await tester.tap(find.bySemanticsLabel('Walk on to the next stone'));
    for (var t = 0; t < 400; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.bySemanticsLabel('Water on the map'));
    await tester.tap(find.bySemanticsLabel('Heights on the map'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, 'trek_route_open_6');
  });

  for (final (name, id, dark) in [
    ('goecha', 'goechala', false),
    ('kgl', 'kashmir-great-lakes', false),
    ('root', 'double-decker-root-bridge', true),
    ('coast', 'gokarna-coast', false),
    ('saddle', 'saddle-peak', false),
    ('fort', 'rajmachi', true),
  ]) {
    testWidgets('route $name', (tester) async {
      await pumpScreen(tester, RouteMapScreen(trekId: id), dark: dark);
      await letSettle(tester);
      await shoot(tester, 'trek_route_${name}_0');
      await walk(tester, .3);
      await shoot(tester, 'trek_route_${name}_1');
      await walk(tester, .55);
      await shoot(tester, 'trek_route_${name}_2');
      await tester.tap(find.bySemanticsLabel('See the whole route'));
      await letSettle(tester);
      await shoot(tester, 'trek_route_${name}_3');
    });
  }

  testWidgets('route small', (tester) async {
    await pumpScreen(
      tester,
      const RouteMapScreen(trekId: 'kedarkantha'),
      size: _small,
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'trek_route_small_0');
    await walk(tester, .5);
    await shoot(tester, 'trek_route_small_1');
  });
}
