import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/features/you/credits_mark.dart';
import 'package:trekperience/features/you/credits_screen.dart';
import 'package:trekperience/features/you/helplines_screen.dart';
import 'package:trekperience/features/you/notifications_screen.dart';
import 'package:trekperience/features/you/settings_screen.dart';

import '../support/whole_app.dart';

// Run with: flutter test test/shots/you_more_shot.dart
// Helplines, settings, notifications and credits, to build/shots/youm_*.png.

Future<void> scroll(WidgetTester tester, double by) async {
  final page = find.byType(CustomScrollView).first;
  // In two goes: what draws itself looks where it is while the page moves.
  await tester.drag(page, Offset(0, 24 - by));
  await tester.pump();
  await tester.drag(page, const Offset(0, -24 - kTouchSlop));
  await letSettle(tester);
}

const small = Size(320, 640);

void main() {
  setUpAll(loadFonts);

  for (final (name, who, dark) in [
    ('guest', null, false),
    ('member', 'u-ananya', false),
    ('leader_dark', 'u-stanzin', true),
  ]) {
    testWidgets('helplines, $name', (tester) async {
      await pumpScreen(tester, const HelplinesScreen(), as: who, dark: dark);
      await shoot(tester, 'youm_help_${name}_0');
      await scroll(tester, 230);
      await shoot(tester, 'youm_help_${name}_1');
      await scroll(tester, 560);
      await shoot(tester, 'youm_help_${name}_2');
    });
  }

  testWidgets('helplines, small', (tester) async {
    await pumpScreen(tester, const HelplinesScreen(), size: small, textScale: 1.6, still: true);
    for (var i = 0; i < 6; i++) {
      await shoot(tester, 'youm_help_small_$i');
      await scroll(tester, 430);
    }
  });

  // With the whole app around it, because choosing night changes all of it.
  testWidgets('settings, night falls', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya');
    await app.go(Routes.settings, 2);
    await shoot(tester, 'youm_set_day');
    await tester.tap(find.text('Night'));
    await tester.pump();
    for (final (i, ms) in const [700, 800, 250, 120, 120, 120, 200, 1400].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'youm_set_turn_$i');
    }
    await tester.tap(find.text('Day'));
    await tester.pump();
    for (final (i, ms) in const [1400, 350, 300].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'youm_set_dawn_$i');
    }
  });

  testWidgets('settings, scrolled', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    await scroll(tester, 560);
    await shoot(tester, 'youm_set_1');
    await scroll(tester, 560);
    await shoot(tester, 'youm_set_2');
    await tester.tap(find.text('Start the demo afresh'));
    await letSettle(tester);
    final hold = await tester.startGesture(
      tester.getCenter(find.text('Hold to start afresh').first),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 850));
    await shoot(tester, 'youm_set_hold');
    await hold.up();
    await letSettle(tester);
  });

  testWidgets('settings, dark', (tester) async {
    await pumpScreen(tester, const SettingsScreen(), as: 'u-stanzin', dark: true);
    await scroll(tester, 480);
    await shoot(tester, 'youm_set_dark');
  });

  testWidgets('settings, small', (tester) async {
    await pumpScreen(tester, const SettingsScreen(), size: small, textScale: 1.6, still: true);
    for (var i = 0; i < 6; i++) {
      await shoot(tester, 'youm_set_small_$i');
      await scroll(tester, 430);
    }
  });

  for (final (name, who, dark) in [
    ('member', 'u-ananya', false),
    ('organiser', 'u-meera', false),
    ('admin_dark', 'u-kabir', true),
  ]) {
    testWidgets('notices, $name', (tester) async {
      await pumpScreen(tester, const NotificationsScreen(), as: who, dark: dark);
      await shoot(tester, 'youm_notes_${name}_0');
      await scroll(tester, 560);
      await shoot(tester, 'youm_notes_${name}_1');
    });
  }

  testWidgets('notices, the suns go down', (tester) async {
    await pumpScreen(tester, const NotificationsScreen(), as: 'u-ananya');
    final row = find.byType(Dismissible).first;
    final drag = await tester.startGesture(tester.getCenter(row));
    await drag.moveBy(const Offset(30, 0));
    await drag.moveBy(const Offset(90, 0));
    await tester.pump();
    await shoot(tester, 'youm_notes_swipe');
    await drag.cancel();
    await letSettle(tester);
    await tester.tap(find.text('Mark all as read'));
    await tester.pump();
    for (final (i, ms) in const [250, 200, 250, 700].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'youm_notes_set_$i');
    }
  });

  testWidgets('notices, small', (tester) async {
    await pumpScreen(
      tester,
      const NotificationsScreen(),
      as: 'u-meera',
      size: small,
      textScale: 1.6,
      still: true,
    );
    for (var i = 0; i < 3; i++) {
      await shoot(tester, 'youm_notes_small_$i');
      await scroll(tester, 430);
    }
  });

  testWidgets('notices, none', (tester) async {
    await pumpScreen(
      tester,
      const NotificationsScreen(),
      overrides: [myNoticesProvider.overrideWithValue(const [])],
    );
    await shoot(tester, 'youm_notes_none');
  });

  testWidgets('credits', (tester) async {
    await pumpScreen(tester, const CreditsScreen());
    await shoot(tester, 'youm_cred_0');
    await tester.tap(find.byType(CreditsMark));
    await tester.tapAt(tester.getTopLeft(find.byType(CreditsMark)) + const Offset(50, 70));
    await tester.pump();
    for (final (i, ms) in const [700, 350, 350, 1200].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'youm_cred_paint_$i');
    }
    await scroll(tester, 640);
    await shoot(tester, 'youm_cred_1');
    await tester.scrollUntilVisible(
      find.text('Read all licences'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await letSettle(tester, 1);
    await tester.tap(find.text('Read all licences').hitTestable());
    await letSettle(tester);
    await shoot(tester, 'youm_cred_licences');
  });

  testWidgets('credits, dark', (tester) async {
    await pumpScreen(tester, const CreditsScreen(), dark: true);
    await shoot(tester, 'youm_cred_dark');
  });

  testWidgets('credits, small', (tester) async {
    await pumpScreen(tester, const CreditsScreen(), size: small, textScale: 1.6, still: true);
    for (var i = 0; i < 5; i++) {
      await shoot(tester, 'youm_cred_small_$i');
      await scroll(tester, 430);
    }
  });

  // Opened from the You tab, with a way back, and with what comes out of them.
  testWidgets('sheets', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya', dark: true);
    await app.go(Routes.you);
    app.router.push(Routes.helplines).ignore();
    await letSettle(tester);
    await shoot(tester, 'youm_sheet_help');
    await scroll(tester, 300);
    await tester.tap(find.text('Another place'));
    await letSettle(tester);
    await tester.enterText(find.byType(TextField), 'man');
    await letSettle(tester, 1);
    await shoot(tester, 'youm_sheet_place');
    await app.go(Routes.credits);
    await scroll(tester, 200);
    await tester.tap(find.text('See the pages'));
    await letSettle(tester);
    await tester.tap(find.text('Kedarkantha'));
    await letSettle(tester);
    await shoot(tester, 'youm_sheet_pages');
  });

  testWidgets('helplines, the end', (tester) async {
    await pumpScreen(tester, const HelplinesScreen(), as: 'u-ishaan');
    for (var i = 0; i < 6; i++) {
      await scroll(tester, 700);
    }
    await shoot(tester, 'youm_help_end');
  });
}
