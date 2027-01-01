import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/features/you/journal_screen.dart';
import 'package:trekperience/features/you/passport_screen.dart';
import 'package:trekperience/features/you/stamp_art.dart';
import 'package:trekperience/features/you/turning_stone.dart';
import 'package:trekperience/features/you/you_screen.dart';

import '../support/app.dart';

// Run with: flutter test test/shots/you_shot.dart
// Pictures of the you area, to build/shots/you_*.png.

class _Stamps extends ConsumerWidget {
  const _Stamps();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: const Color(0xFFF5EFE0),
    body: Wrap(
      children: [
        for (final trek in ref.watch(liveTreksProvider))
          StampMark(trek: trek, date: DateTime(2026, 5, 14), size: 190),
      ],
    ),
  );
}

Future<void> scroll(WidgetTester tester, double by) async {
  final page = find.byType(CustomScrollView).first;
  // In two goes: what draws itself looks where it is while the page moves.
  await tester.drag(page, Offset(0, 24 - by));
  await tester.pump();
  await tester.drag(page, const Offset(0, -24 - kTouchSlop));
  await letSettle(tester);
}

/// Pictures of a screen from its very first moment: one after each of the
/// [waits], in milliseconds.
Future<void> film(
  WidgetTester tester,
  Widget screen,
  String name,
  List<int> waits, {
  String as = 'u-ananya',
  bool dark = false,
}) async {
  final isUp = ValueNotifier(false);
  addTearDown(isUp.dispose);
  await pumpScreen(
    tester,
    ValueListenableBuilder(
      valueListenable: isUp,
      builder: (_, up, _) => up ? screen : const Scaffold(),
    ),
    as: as,
    dark: dark,
  );
  isUp.value = true;
  await tester.pump();
  await tester.pump();
  for (final (i, wait) in waits.indexed) {
    await tester.pump(Duration(milliseconds: wait));
    await shoot(tester, '${name}_$i');
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('stamps', (tester) async {
    await pumpScreen(tester, const _Stamps(), size: const Size(1150, 980));
    await shoot(tester, 'you_stamps');
  });

  for (final (name, who) in [
    ('explorer', 'u-ishaan'),
    ('member', 'u-ananya'),
    ('leader', 'u-stanzin'),
    ('organiser', 'u-meera'),
    ('admin', 'u-kabir'),
    ('paused', 'u-pankaj'),
  ]) {
    testWidgets('you tab, $name', (tester) async {
      await pumpScreen(tester, const YouScreen(), as: who, tab: Routes.you);
      await shoot(tester, 'you_tab_$name');
      await scroll(tester, 560);
      await shoot(tester, 'you_tab_${name}_2');
    });
  }

  testWidgets('you tab, the stone turns', (tester) async {
    await pumpScreen(tester, const YouScreen(), tab: Routes.you);
    final stone = find.byType(TurningStone);
    await tester.tap(stone);
    await tester.pump();
    for (final (i, ms) in const [170, 90, 90].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'you_stone_turn_$i');
    }
    await letSettle(tester);
    await shoot(tester, 'you_stone_back');
  });

  testWidgets('passport, opening', (tester) async {
    await film(tester, const PassportScreen(), 'you_passport_open', const [
      200, 560, 110, 110, 110, 110, 110, 110, 110, 110, 160, 160, 160, 300, 300, 1400, //
    ]);
  });

  testWidgets('passport, a page in the hand', (tester) async {
    await pumpScreen(tester, const PassportScreen());
    await letSettle(tester, 4);
    final finger = await tester.startGesture(const Offset(340, 480));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-10, 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'you_passport_hand_0');
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(-10, 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'you_passport_hand_1');
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shoot(tester, 'you_passport_hand_2');
    await letSettle(tester);
    await shoot(tester, 'you_passport_hand_3');
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await letSettle(tester);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await letSettle(tester);
    await shoot(tester, 'you_passport_hand_4');
  });

  testWidgets('passport, all of it', (tester) async {
    for (final (name, who, dark) in [
      ('member', 'u-ananya', false),
      ('leader_dark', 'u-stanzin', true),
      ('empty', 'u-ishaan', false),
    ]) {
      await pumpScreen(tester, const PassportScreen(), as: who, dark: dark);
      await letSettle(tester, 3);
      for (var i = 0; i < 4; i++) {
        await shoot(tester, 'you_passport_${name}_$i');
        await scroll(tester, 640);
        await letSettle(tester);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('journal, walking up', (tester) async {
    await film(tester, const JournalScreen(), 'you_journal_walk', const [60, 700, 500, 500, 1400]);
  });

  testWidgets('journal', (tester) async {
    for (final (name, who, dark) in [
      ('member', 'u-ananya', false),
      ('leader_dark', 'u-stanzin', true),
      ('empty', 'u-pankaj', false),
      ('explorer', 'u-ishaan', false),
    ]) {
      await pumpScreen(tester, const JournalScreen(), as: who, dark: dark);
      await letSettle(tester);
      await shoot(tester, 'you_journal_$name');
      if (name == 'member') {
        await scroll(tester, 520);
        await shoot(tester, 'you_journal_${name}_2');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('journal, writing one down', (tester) async {
    await pumpScreen(tester, const JournalScreen());
    await letSettle(tester);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await letSettle(tester);
    await shoot(tester, 'you_journal_pick');
    await tester.tap(find.text('Kuari Pass').last);
    await letSettle(tester);
    await shoot(tester, 'you_journal_form');
    await tester.tap(find.text('Turned back'));
    await letSettle(tester);
    await shoot(tester, 'you_journal_form_2');
    await tester.tap(find.text('As well as you remember'));
    await letSettle(tester);
    await shoot(tester, 'you_journal_date');
  });

  testWidgets('you tab, arriving', (tester) async {
    await pumpScreen(tester, const YouScreen(), as: 'u-kabir', tab: Routes.you);
    await tester.tap(find.byType(TurningStone));
    await letSettle(tester);
    await shoot(tester, 'you_stone_back_admin');
  });

  for (final (name, who) in [
    ('explorer', 'u-ishaan'),
    ('member', 'u-ananya'),
    ('leader', 'u-stanzin'),
  ]) {
    testWidgets('you tab, dark, $name', (tester) async {
      await pumpScreen(
        tester,
        const YouScreen(),
        as: who,
        tab: Routes.you,
        dark: true,
        now: DateTime(2027, 1, 9, 21, 20),
      );
      await shoot(tester, 'you_tab_dark_$name');
      await scroll(tester, 560);
      await shoot(tester, 'you_tab_dark_${name}_2');
    });
  }

  for (final (name, who) in [
    ('member', 'u-ananya'),
    ('organiser', 'u-meera'),
    ('explorer', 'u-ishaan'),
  ]) {
    testWidgets('you tab, small, $name', (tester) async {
      await pumpScreen(
        tester,
        const YouScreen(),
        as: who,
        tab: Routes.you,
        size: const Size(320, 640),
        textScale: 1.6,
      );
      await shoot(tester, 'you_tab_small_$name');
      await scroll(tester, 470);
      await shoot(tester, 'you_tab_small_${name}_2');
      await scroll(tester, 470);
      await shoot(tester, 'you_tab_small_${name}_3');
    });
  }
}
