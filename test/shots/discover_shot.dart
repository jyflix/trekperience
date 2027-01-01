import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/features/discover/compare_screen.dart';
import 'package:trekperience/features/discover/explore_screen.dart';
import 'package:trekperience/features/discover/home_screen.dart';
import 'package:trekperience/features/discover/saved_screen.dart';
import 'package:trekperience/features/discover/season_dial.dart';
import 'package:trekperience/features/discover/season_dial_screen.dart';

import '../support/app.dart';

/// Moves Ananya's next trip, to see the page on other days of it.
Override brahmatalFrom(DateTime start) => nextTripProvider.overrideWith((ref) {
  final trip = ref.watch(myTripsProvider).firstWhere((trip) => trip.trek.id == 'brahmatal');
  return Trip(
    booking: trip.booking,
    batch: trip.batch.copyWith(start: start),
    trek: trip.trek,
  );
});

/// Renders the discover screens to build/shots/discover_*.png.
void main() {
  setUpAll(loadFonts);

  /// Opens [screen] on top of another page, so it has a way back.
  Future<void> push(WidgetTester tester, Widget screen) async {
    final context = tester.element(find.byType(Placeholder));
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)));
    await letSettle(tester);
  }

  testWidgets('explore stones', (tester) async {
    await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
    await shoot(tester, 'discover_explore');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -700));
    await letSettle(tester);
    await shoot(tester, 'discover_explore_scrolled');
  });

  testWidgets('explore dark', (tester) async {
    await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore, dark: true);
    await shoot(tester, 'discover_explore_dark');
  });

  testWidgets('explore fold', (tester) async {
    await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
    await tester.tap(find.text('Map'));
    await tester.pump();
    for (final ms in [200, 400, 600, 800, 1000]) {
      await tester.pump(const Duration(milliseconds: 200));
      await shoot(tester, 'discover_fold_$ms');
    }
    await letSettle(tester);
    await shoot(tester, 'discover_map');

    // Guru Shikhar stands alone in Rajasthan.
    final map = tester.getRect(find.byType(IndiaMap));
    await tester.tapAt(map.topLeft + const Offset(82, 178));
    await letSettle(tester);
    await shoot(tester, 'discover_map_picked');
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 900);
    await letSettle(tester);
    await shoot(tester, 'discover_map_swiped');
    await tester.tap(find.text('Stones'));
    await tester.pump();
    for (final ms in [200, 400, 600, 800]) {
      await tester.pump(const Duration(milliseconds: 200));
      await shoot(tester, 'discover_unfold_$ms');
    }
  });

  testWidgets('explore filters', (tester) async {
    await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
    await tester.tap(find.text('Filters'));
    await letSettle(tester);
    await shoot(tester, 'discover_filters');
  });

  testWidgets('explore nothing', (tester) async {
    await pumpScreen(tester, const ExploreScreen(), tab: Routes.explore);
    await tester.enterText(find.byType(TextField), 'chader');
    await letSettle(tester);
    await shoot(tester, 'discover_explore_nothing');
    await tester.enterText(find.byType(TextField), 'zzzz');
    await letSettle(tester);
    await tester.tap(find.text('Map'));
    await letSettle(tester);
    await shoot(tester, 'discover_map_nothing');
  });

  testWidgets('explore small', (tester) async {
    await pumpScreen(
      tester,
      const ExploreScreen(),
      tab: Routes.explore,
      size: const Size(320, 640),
      textScale: 1.6,
    );
    await shoot(tester, 'discover_explore_small');
    await tester.tap(find.text('Map'));
    await letSettle(tester);
    await shoot(tester, 'discover_map_small');
    // Saddle Peak, out at sea.
    await tester.tapAt(const Offset(214, 332));
    await letSettle(tester);
    await shoot(tester, 'discover_map_small_picked');
  });

  Future<void> down(WidgetTester tester, String name, {int times = 2}) async {
    for (var i = 1; i <= times; i++) {
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -560));
      await tester.pump();
      // Whatever draws itself on arrival looks again with the next movement.
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -24));
      await letSettle(tester);
      await shoot(tester, '${name}_$i');
    }
  }

  testWidgets('home trip', (tester) async {
    await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
    await letSettle(tester);
    await shoot(tester, 'discover_home');
    await down(tester, 'discover_home', times: 4);
  });

  testWidgets('home trip dark', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      tab: Routes.home,
      dark: true,
      now: DateTime(2027, 1, 9, 19, 30),
    );
    await letSettle(tester);
    await shoot(tester, 'discover_home_dark');
    await down(tester, 'discover_home_dark');
  });

  testWidgets('home walk', (tester) async {
    final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
    await letSettle(tester);
    final bag = world.read(packingProvider('brahmatal').notifier);
    final packed = world.read(packingProvider('brahmatal')).packed;
    for (final item in world.read(packingListProvider('brahmatal'))) {
      if (!packed.contains(item.id)) bag.toggle(item.id);
    }
    world
        .read(permitsDoneProvider('brahmatal').notifier)
        .toggle(world.read(trekByIdProvider('brahmatal'))!.permits.first.name);
    await tester.pump();
    for (var i = 1; i <= 3; i++) {
      for (var n = 0; n < 7; n++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shoot(tester, 'discover_home_walk_$i');
    }
    await letSettle(tester);
    await shoot(tester, 'discover_home_ready');
  });

  testWidgets('home on the trail', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      tab: Routes.home,
      overrides: [brahmatalFrom(DateTime(2027, 1, 7))],
    );
    await letSettle(tester);
    await shoot(tester, 'discover_home_trail');
    await down(tester, 'discover_home_trail', times: 1);
  });

  testWidgets('home without a trip', (tester) async {
    final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
    while (world.read(nextTripProvider) != null) {
      world.read(bookingsProvider.notifier).cancel(world.read(nextTripProvider)!.booking.id);
    }
    await letSettle(tester);
    await shoot(tester, 'discover_home_free');
    await down(tester, 'discover_home_free');
  });

  testWidgets('home small', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      tab: Routes.home,
      size: const Size(320, 640),
      textScale: 1.6,
    );
    await letSettle(tester);
    await shoot(tester, 'discover_home_small');
    await down(tester, 'discover_home_small', times: 3);
  });

  /// Puts a thumb on the rim, a little left of the foot of the wheel, and
  /// turns it by [months].
  Future<TestGesture> turn(WidgetTester tester, double months) async {
    final dial = tester.getRect(find.byType(SeasonDial));
    final arm = dial.width / 2 - 30;
    Offset rim(double angle) => dial.center + Offset(math.sin(angle), -math.cos(angle)) * arm;
    const from = 2.4, steps = 30;
    final thumb = await tester.startGesture(rim(from));
    for (var i = 1; i <= steps; i++) {
      await thumb.moveTo(rim(from - months * math.pi / 6 * i / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    return thumb;
  }

  Future<void> belowDial(WidgetTester tester, String name, {int times = 1}) async {
    for (var i = 1; i <= times; i++) {
      await tester.dragFrom(const Offset(40, 560), const Offset(0, -430));
      await letSettle(tester);
      await shoot(tester, '${name}_$i');
    }
  }

  testWidgets('season dial', (tester) async {
    await pumpScreen(tester, const Placeholder());
    await push(tester, const SeasonDialScreen());
    await shoot(tester, 'discover_season');
    await belowDial(tester, 'discover_season', times: 2);
  });

  testWidgets('season dial turning', (tester) async {
    await pumpScreen(tester, const SeasonDialScreen());
    await tester.dragFrom(const Offset(40, 560), const Offset(0, -110));
    await letSettle(tester);
    await shoot(tester, 'discover_season_turn_0');
    final thumb = await turn(tester, 2.45);
    await shoot(tester, 'discover_season_between');
    await thumb.up();
    await letSettle(tester);
    await shoot(tester, 'discover_season_apr');
  });

  testWidgets('season dial months', (tester) async {
    await pumpScreen(tester, const SeasonDialScreen());
    for (var month = 1; month <= 12; month++) {
      await shoot(tester, 'discover_season_m$month');
      await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
      await letSettle(tester, 1);
    }
  });

  testWidgets('season dial dark', (tester) async {
    await pumpScreen(tester, const SeasonDialScreen(), dark: true);
    await shoot(tester, 'discover_season_dark');
    await belowDial(tester, 'discover_season_dark');
  });

  testWidgets('season dial small', (tester) async {
    await pumpScreen(tester, const SeasonDialScreen(), size: const Size(320, 640), textScale: 1.6);
    await shoot(tester, 'discover_season_small');
    await belowDial(tester, 'discover_season_small', times: 3);
  });

  /// Opens the comparison on top of another page, and hands it over.
  Future<void> compare(
    WidgetTester tester, {
    String? a,
    String? b,
    bool dark = false,
    Size size = const Size(390, 844),
    double textScale = 1,
    String as = 'u-ananya',
  }) async {
    await pumpScreen(
      tester,
      const Placeholder(),
      dark: dark,
      size: size,
      textScale: textScale,
      as: as,
    );
    await push(tester, CompareScreen(a: a, b: b));
  }

  testWidgets('compare two', (tester) async {
    await compare(tester, a: 'brahmatal', b: 'sandakphu');
    await shoot(tester, 'discover_compare');
    await down(tester, 'discover_compare', times: 3);
  });

  testWidgets('compare shut', (tester) async {
    await compare(tester, a: 'kedarkantha', b: 'brahmatal', dark: true);
    await shoot(tester, 'discover_compare_dark');
    await down(tester, 'discover_compare_dark', times: 3);
  });

  testWidgets('compare swap', (tester) async {
    await compare(tester, a: 'rajmachi', b: 'goechala');
    await shoot(tester, 'discover_swap_0');
    await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
    await tester.pump();
    for (var i = 1; i <= 4; i++) {
      for (var n = 0; n < 11; n++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'discover_swap_$i');
    }
  });

  testWidgets('compare one', (tester) async {
    await compare(tester, a: 'brahmatal');
    await shoot(tester, 'discover_compare_one');
    await tester.tap(find.text('Goechala'));
    await tester.pump();
    for (var i = 1; i <= 2; i++) {
      for (var n = 0; n < 9; n++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'discover_compare_arrive_$i');
    }
  });

  testWidgets('compare none', (tester) async {
    await compare(tester, as: 'u-ishaan');
    await shoot(tester, 'discover_compare_none');
  });

  testWidgets('compare small', (tester) async {
    await compare(
      tester,
      a: 'double-decker-root-bridge',
      b: 'kashmir-great-lakes',
      size: const Size(320, 640),
      textScale: 1.6,
    );
    await shoot(tester, 'discover_compare_small');
    await down(tester, 'discover_compare_small', times: 7);
  });

  testWidgets('saved stones', (tester) async {
    final world = await pumpScreen(tester, const Placeholder());
    for (final id in ['rajmachi', 'guru-shikhar']) {
      world.read(savedTreksProvider.notifier).toggle(id);
    }
    await push(tester, const SavedScreen());
    await shoot(tester, 'discover_saved');
    await tester.tap(find.text('Compare two'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Guru Shikhar'));
    await letSettle(tester, 1);
    await shoot(tester, 'discover_saved_one');
    await tester.tap(find.text('Rajmachi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shoot(tester, 'discover_saved_stepping');
    await letSettle(tester, 1);
    await shoot(tester, 'discover_saved_two');
    await tester.tap(find.byIcon(Icons.close_rounded));
    await letSettle(tester, 1);
    await tester.tap(find.byIcon(Icons.favorite_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await shoot(tester, 'discover_saved_sinking');
    await letSettle(tester);
    await shoot(tester, 'discover_saved_gone');
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    await shoot(tester, 'discover_saved_back');
  });

  testWidgets('saved dark', (tester) async {
    await pumpScreen(tester, const SavedScreen(), dark: true);
    await shoot(tester, 'discover_saved_dark');
    await down(tester, 'discover_saved_dark', times: 1);
  });

  testWidgets('saved small', (tester) async {
    await pumpScreen(tester, const SavedScreen(), size: const Size(320, 640), textScale: 1.6);
    await shoot(tester, 'discover_saved_small');
    await down(tester, 'discover_saved_small', times: 1);
  });

  testWidgets('saved empty', (tester) async {
    final world = await pumpScreen(tester, const SavedScreen());
    for (final id in world.read(savedTreksProvider)) {
      world.read(savedTreksProvider.notifier).toggle(id);
    }
    await letSettle(tester);
    await shoot(tester, 'discover_saved_empty');
  });

  testWidgets('home after a trek', (tester) async {
    final world = await pumpScreen(tester, const HomeScreen(), tab: Routes.home);
    while (world.read(nextTripProvider) != null) {
      world.read(bookingsProvider.notifier).cancel(world.read(nextTripProvider)!.booking.id);
    }
    world
        .read(journalProvider.notifier)
        .add(trekId: 'kalsubai', startedAt: DateTime(2027, 1, 8, 6));
    await letSettle(tester);
    await shoot(tester, 'discover_home_back');
  });

  testWidgets('saved few', (tester) async {
    final world = await pumpScreen(
      tester,
      const SavedScreen(),
      dark: true,
      size: const Size(320, 640),
      textScale: 1.6,
    );
    world.read(savedTreksProvider.notifier).toggle('rajmachi');
    await letSettle(tester);
    await shoot(tester, 'discover_saved_few');
    await down(tester, 'discover_saved_few', times: 1);
    await tester.tap(find.text('Compare two'));
    await letSettle(tester);
    await shoot(tester, 'discover_saved_few_2');
    await tester.tap(find.byIcon(Icons.close_rounded));
    await down(tester, 'discover_saved_few_end', times: 2);
  });
}
