import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/features/organiser/assign_leaders_screen.dart';
import 'package:trekperience/features/organiser/batch_editor_screen.dart';
import 'package:trekperience/features/organiser/batch_sheet.dart';
import 'package:trekperience/features/organiser/batches_screen.dart';
import 'package:trekperience/features/organiser/organiser_home_screen.dart';
import 'package:trekperience/features/organiser/season_board.dart';
import 'package:trekperience/features/organiser/seat_stone.dart';

import '../support/app.dart';

const _small = Size(320, 640);

void main() {
  setUpAll(loadFonts);

  /// Scrolls the page itself, not anything inside it.
  Future<void> scroll(WidgetTester tester, double by) async {
    final page = find
        .byWidgetPredicate((w) => w is CustomScrollView && w.scrollDirection == Axis.vertical)
        .first;
    final position = tester
        .state<ScrollableState>(find.descendant(of: page, matching: find.byType(Scrollable)).first)
        .position;
    // In two steps, as a finger would: things that draw themselves look at
    // where they are when the page moves.
    position.jumpTo(by - 8);
    await tester.pump();
    position.jumpTo(by);
    await letSettle(tester, 3);
  }

  testWidgets('home', (tester) async {
    await pumpScreen(tester, const OrganiserHomeScreen(), as: 'u-meera', tab: Routes.home);
    await shoot(tester, 'organiser_home');
    await scroll(tester, 420);
    await shoot(tester, 'organiser_home_2');
    await scroll(tester, 1100);
    await shoot(tester, 'organiser_home_3');
  });

  testWidgets('home dark', (tester) async {
    await pumpScreen(
      tester,
      const OrganiserHomeScreen(),
      as: 'u-meera',
      tab: Routes.home,
      dark: true,
    );
    await shoot(tester, 'organiser_home_dark');
    await scroll(tester, 420);
    await shoot(tester, 'organiser_home_dark_2');
    await scroll(tester, 1100);
    await shoot(tester, 'organiser_home_dark_3');
  });

  testWidgets('home small', (tester) async {
    await pumpScreen(
      tester,
      const OrganiserHomeScreen(),
      as: 'u-meera',
      tab: Routes.home,
      size: _small,
      textScale: 1.6,
    );
    await shoot(tester, 'organiser_home_small');
    await scroll(tester, 420);
    await shoot(tester, 'organiser_home_small_2');
    await scroll(tester, 1000);
    await shoot(tester, 'organiser_home_small_3');
    await scroll(tester, 1700);
    await shoot(tester, 'organiser_home_small_4');
  });

  testWidgets('seat stones', (tester) async {
    for (final dark in [false, true]) {
      await pumpScreen(
        tester,
        Scaffold(
          body: Center(
            child: Wrap(
              spacing: 30,
              runSpacing: 30,
              children: [
                for (final (sold, outside) in [(0, 0), (4, 3), (9, 3), (14, 5)])
                  SeatStone(capacity: 14, sold: sold, outside: outside, width: 120, seed: sold + 1),
                const SeatStone(capacity: 20, sold: 20, outside: 19, width: 62),
                const SeatStone(capacity: 14, sold: 9, width: 62, over: true),
                const SeatStone(capacity: 14, sold: 9, width: 62, t: .46),
                const SeatStone(capacity: 1, sold: 1, width: 62),
              ],
            ),
          ),
        ),
        dark: dark,
      );
      await shoot(tester, dark ? 'organiser_stones_dark' : 'organiser_stones');
    }
  });

  testWidgets('batch sheet', (tester) async {
    for (final (name, dark, size, scale) in [
      ('', false, const Size(390, 844), 1.0),
      ('_dark', true, const Size(390, 844), 1.0),
      ('_small', false, _small, 1.6),
    ]) {
      await pumpScreen(
        tester,
        const OrganiserHomeScreen(),
        as: 'u-meera',
        tab: Routes.home,
        dark: dark,
        size: size,
        textScale: scale,
      );
      final home = tester.element(find.byType(OrganiserHomeScreen));
      showBatch(home, 'ba-brahmatal-20270115');
      await letSettle(tester);
      await shoot(tester, 'organiser_batch$name');
      await tester.ensureVisible(find.text('Call off'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Call off'));
      await letSettle(tester, 1);
      await letSettle(tester);
      await shoot(tester, 'organiser_batch${name}_call_off');
    }
  });

  testWidgets('batches', (tester) async {
    for (final (name, dark) in [('', false), ('_dark', true)]) {
      await pumpScreen(
        tester,
        const BatchesScreen(),
        as: 'u-meera',
        tab: Routes.batches,
        dark: dark,
      );
      await shoot(tester, 'organiser_batches$name');
      await scroll(tester, 360);
      await shoot(tester, 'organiser_batches${name}_scrolled');
      await scroll(tester, 8);
      final board = tester.state<SeasonBoardState>(find.byType(SeasonBoard));
      board.travelTo(DateTime(2027, 2, 12));
      await letSettle(tester, 3);
      await shoot(tester, 'organiser_batches${name}_empty_week');
      board.travelTo(DateTime(2027, 6, 2));
      await letSettle(tester, 3);
      await shoot(tester, 'organiser_batches${name}_june');
      board.travelTo(DateTime(2026, 8, 12));
      await letSettle(tester, 3);
      await shoot(tester, 'organiser_batches${name}_past');
    }
  });

  testWidgets('batches in motion', (tester) async {
    await pumpScreen(tester, const BatchesScreen(), as: 'u-meera', tab: Routes.batches);
    final board = find.byType(SeasonBoard);
    final top = tester.getTopLeft(board);
    final finger = await tester.startGesture(top + const Offset(300, 150));
    for (var i = 0; i < 16; i++) {
      await finger.moveBy(const Offset(-16, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'organiser_batches_dragging');
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shoot(tester, 'organiser_batches_thrown');
    await letSettle(tester, 3);
    await shoot(tester, 'organiser_batches_rested');
    tester.state<SeasonBoardState>(board).travelTo(DateTime(2027, 1, 9));
    await letSettle(tester, 3);
    await tester.tapAt(top + const Offset(60, 148));
    await letSettle(tester, 1);
    await shoot(tester, 'organiser_batches_trek');
    await scroll(tester, 420);
    await shoot(tester, 'organiser_batches_trek_2');
  });

  testWidgets('batches small', (tester) async {
    await pumpScreen(
      tester,
      const BatchesScreen(),
      as: 'u-meera',
      tab: Routes.batches,
      size: _small,
      textScale: 1.6,
    );
    await shoot(tester, 'organiser_batches_small');
    await scroll(tester, 330);
    await shoot(tester, 'organiser_batches_small_2');
    await scroll(tester, 760);
    await shoot(tester, 'organiser_batches_small_3');
  });

  testWidgets('editor', (tester) async {
    for (final (name, dark) in [('', false), ('_dark', true)]) {
      await pumpScreen(tester, const BatchEditorScreen(), as: 'u-meera', dark: dark);
      await shoot(tester, 'organiser_editor${name}_choose');
      await tester.tap(find.byType(TrekStone).first);
      await letSettle(tester);
      await shoot(tester, 'organiser_editor${name}_when');
      await tester.tap(find.text('22'));
      await letSettle(tester);
      await scroll(tester, 300);
      await shoot(tester, 'organiser_editor${name}_days');
      await scroll(tester, 900);
      await shoot(tester, 'organiser_editor${name}_seats');
      await scroll(tester, 1500);
      await shoot(tester, 'organiser_editor${name}_leader');
      await scroll(tester, 2600);
      await shoot(tester, 'organiser_editor${name}_preview');
    }
  });

  testWidgets('editor states', (tester) async {
    Future<void> month(String name) async {
      await tester.ensureVisible(find.text(name));
      await letSettle(tester, 1);
      await tester.tap(find.text(name));
      await letSettle(tester);
    }

    await pumpScreen(
      tester,
      const BatchEditorScreen(batchId: 'ba-brahmatal-20270115'),
      as: 'u-meera',
    );
    await scroll(tester, 300);
    await shoot(tester, 'organiser_editor_edit');
    await tester.tap(find.text('31'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await shoot(tester, 'organiser_editor_brushing');
    await letSettle(tester);
    await month('May');
    await shoot(tester, 'organiser_editor_between');
    await month('Jul');
    await shoot(tester, 'organiser_editor_shut');
    await scroll(tester, 1600);
    await tester.tap(find.text('Pema'));
    await letSettle(tester);
    await shoot(tester, 'organiser_editor_free_leader');

    await pumpScreen(
      tester,
      const BatchEditorScreen(batchId: 'ba-brahmatal-20270108'),
      as: 'u-meera',
    );
    await shoot(tester, 'organiser_editor_on_trail');
    await pumpScreen(tester, const BatchEditorScreen(batchId: 'ba-nothing'), as: 'u-meera');
    await shoot(tester, 'organiser_editor_not_mine');
  });

  testWidgets('editor small', (tester) async {
    await pumpScreen(
      tester,
      const BatchEditorScreen(batchId: 'ba-brahmatal-20270131'),
      as: 'u-meera',
      size: _small,
      textScale: 1.6,
    );
    for (final (i, by) in const [0, 520, 1000, 1500, 2000, 2500].indexed) {
      if (by > 0) await scroll(tester, by.toDouble());
      await shoot(tester, 'organiser_editor_small_$i');
    }
  });

  testWidgets('assign', (tester) async {
    for (final dark in [false, true]) {
      final mode = dark ? '_dark' : '';
      await pumpScreen(tester, const AssignLeadersScreen(), as: 'u-meera', dark: dark);
      await shoot(tester, 'organiser_assign$mode');

      // A leader is carried up to a batch.
      final hand = await tester.startGesture(tester.getCenter(find.text('BP')));
      await hand.moveBy(const Offset(0, -24));
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 12; i++) {
        await hand.moveBy(const Offset(-6, -22));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'organiser_assign_carrying$mode');
      final slot = tester.getTopLeft(find.text('Brahmatal').first) + const Offset(-20, 60);
      await hand.moveTo(slot);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'organiser_assign_over$mode');
      await hand.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      await shoot(tester, 'organiser_assign_snap$mode');
      await letSettle(tester);
      await shoot(tester, 'organiser_assign_done$mode');

      // One after the other, and someone who is busy.
      await tester.tap(find.text('All batches'));
      await letSettle(tester);
      await tester.ensureVisible(find.text('Stanzin').last);
      await letSettle(tester, 1);
      await tester.tap(find.text('Stanzin').last);
      await letSettle(tester);
      await shoot(tester, 'organiser_assign_picked$mode');
    }
  });

  testWidgets('assign small', (tester) async {
    await pumpScreen(
      tester,
      const AssignLeadersScreen(),
      as: 'u-meera',
      size: _small,
      textScale: 1.6,
    );
    await shoot(tester, 'organiser_assign_small');
    await scroll(tester, 260);
    await shoot(tester, 'organiser_assign_small_2');
    await tester.tap(find.text('Arjun'));
    await letSettle(tester);
    await shoot(tester, 'organiser_assign_small_3');
  });
}
