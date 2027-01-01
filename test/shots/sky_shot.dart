import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Navigator, Size;
import 'package:trekperience/features/sky/night_strip.dart';
import 'package:trekperience/features/sky/sky_screen.dart';

import '../features/sky_hand.dart';
import '../support/app.dart';

final evening = DateTime(2027, 1, 9, 19, 45);

Future<void> scrub(WidgetTester tester, double to) async {
  final strip = tester.getRect(find.byType(NightStrip));
  final finger = await tester.startGesture(strip.centerLeft + Offset(strip.width * .12, -10));
  for (var i = 1; i <= 20; i++) {
    await finger.moveTo(strip.centerLeft + Offset(strip.width * (.12 + (to - .12) * i / 20), -10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await shoot(tester, 'sky_scrub_${(to * 100).round()}');
  await finger.up();
  await letSettle(tester);
}

/// Opens the list and chooses the line that begins with [name].
Future<void> choose(WidgetTester tester, String name, {SkyHand? hand}) async {
  await tester.tap(find.bySemanticsLabel('What is up'));
  await letSettle(tester);
  final row = find.bySemanticsLabel(RegExp('^$name'));
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
  hand == null ? await letSettle(tester, 3) : await hand.look(tester, 300, 30, beats: 100);
}

void main() {
  setUpAll(loadFonts);
  others();

  testWidgets('turning', (tester) async {
    await pumpScreen(tester, const SkyScreen(trekId: 'kedarkantha'), now: evening);
    await choose(tester, 'Dhruva');
    await tester.tap(find.bySemanticsLabel('Close'));
    await letSettle(tester);
    await scrub(tester, .62);
    await shoot(tester, 'sky_north_after');
  });

  testWidgets('summer', (tester) async {
    await pumpScreen(
      tester,
      const SkyScreen(trekId: 'markha-valley'),
      now: DateTime(2027, 7, 4, 22, 30),
    );
    await choose(tester, 'Vrishchika');
    await shoot(tester, 'sky_summer');
    await tester.tap(find.bySemanticsLabel('Close'));
    await letSettle(tester);
    await shoot(tester, 'sky_summer_open');
  });

  testWidgets('phone', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    final hand = SkyHand();
    await tester.tap(find.bySemanticsLabel('Point the phone at the sky'));
    await tester.pump();
    await hand.look(tester, 300, 30);
    await shoot(tester, 'sky_phone');
    await choose(tester, 'Mriga', hand: hand);
    await shoot(tester, 'sky_phone_guide');
    await hand.look(tester, 112, 44, beats: 250);
    await shoot(tester, 'sky_phone_found');
    await tester.tap(find.bySemanticsLabel('Close'));
    await hand.look(tester, 112, 44, strength: 120);
    await shoot(tester, 'sky_phone_lost');
  });

  testWidgets('place', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: DateTime(2027, 1, 9, 18, 5));
    await shoot(tester, 'sky_dusk');
    await tester.tap(find.textContaining('Night sky, '));
    await letSettle(tester);
    await shoot(tester, 'sky_place');
  });

  testWidgets('no compass', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    SkyHand(compass: false);
    await tester.tap(find.bySemanticsLabel('Point the phone at the sky'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await shoot(tester, 'sky_no_compass');
  });

  testWidgets('small', (tester) async {
    await pumpScreen(
      tester,
      const SkyScreen(),
      now: evening,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'sky_small');
    await scrub(tester, .8);
    await shoot(tester, 'sky_small_later');
    await tester.tap(find.bySemanticsLabel('What is up'));
    await letSettle(tester);
    await shoot(tester, 'sky_small_list');
    Navigator.of(tester.element(find.textContaining('This is the sky without clouds'))).pop();
    await letSettle(tester);
    await choose(tester, 'Dhruva');
    await shoot(tester, 'sky_small_card');
  });

  testWidgets('open', (tester) async {
    await pumpScreen(tester, const SkyScreen());
    await shoot(tester, 'sky_open');
  });

  testWidgets('scrub', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    await shoot(tester, 'sky_now');
    await scrub(tester, .5);
    await shoot(tester, 'sky_later');
    await scrub(tester, .97);
    await shoot(tester, 'sky_dawn');
  });

  testWidgets('pick', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    await tester.tap(find.bySemanticsLabel('What is up'));
    await letSettle(tester);
    await shoot(tester, 'sky_list');
    await tester.drag(find.textContaining('without clouds'), const Offset(0, -2000));
    await letSettle(tester);
    await shoot(tester, 'sky_list_end');
    await tester.drag(find.textContaining('is drawn, not surveyed'), const Offset(0, 2000));
    await letSettle(tester);
    await tester.tap(find.textContaining('Krittika').first);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'sky_glide');
    await letSettle(tester);
    await shoot(tester, 'sky_card');
  });
}

/// Other camps and other nights, for the look of the land, the Moon and the
/// pole.
void others() {
  for (final (name, trek, now, dark) in [
    ('full_moon', 'hampta-pass', DateTime(2027, 9, 15, 22, 30), true),
    ('south', 'meesapulimala', DateTime(2027, 2, 6, 2, 0), true),
    ('ladakh', 'markha-valley', DateTime(2027, 8, 3, 21, 30), false),
    ('coast', 'gokarna-coast', DateTime(2027, 1, 12, 19, 30), false),
  ]) {
    testWidgets(name, (tester) async {
      await pumpScreen(
        tester,
        SkyScreen(trekId: trek),
        now: now,
        dark: dark,
      );
      await shoot(tester, 'sky_$name');
      await tester.tap(find.bySemanticsLabel('What is up'));
      await letSettle(tester);
      await shoot(tester, 'sky_${name}_list');
      final row = find.bySemanticsLabel(RegExp('^Dhruva'));
      if (row.evaluate().isEmpty) return;
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await letSettle(tester);
      await shoot(tester, 'sky_${name}_dhruva');
    });
  }
}
