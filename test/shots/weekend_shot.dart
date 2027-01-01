import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/features/discover/home_screen.dart';
import 'package:trekperience/features/discover/long_weekends_screen.dart';

import '../support/app.dart';

// Run with: flutter test test/shots/weekend_shot.dart

void main() {
  setUpAll(loadFonts);

  Future<void> down(WidgetTester tester, double by) async {
    await tester.drag(find.byType(Scrollable).first, Offset(0, -by));
    await letSettle(tester);
  }

  for (final dark in [false, true]) {
    testWidgets('long weekends${dark ? ', dark' : ''}', (tester) async {
      await pumpScreen(tester, const LongWeekendsScreen(), as: 'u-ananya', dark: dark);
      final name = dark ? 'weekend_dark' : 'weekend';
      await shoot(tester, '${name}_1');
      await down(tester, 480);
      await shoot(tester, '${name}_2');
      await down(tester, 620);
      await shoot(tester, '${name}_3');
      await down(tester, 9000);
      await shoot(tester, '${name}_4');
    });
  }

  testWidgets('giving leave', (tester) async {
    await pumpScreen(tester, const LongWeekendsScreen(), as: 'u-ananya');
    await down(tester, 130);
    await tester.tap(find.text('None'));
    await letSettle(tester);
    await shoot(tester, 'weekend_none', scale: 1);
    await tester.tap(find.text('1 day'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 90));
      await shoot(tester, 'weekend_give_$i', scale: 1);
    }
  });

  testWidgets('the line at home', (tester) async {
    await pumpScreen(tester, const HomeScreen(), as: 'u-ishaan', tab: Routes.home);
    await shoot(tester, 'weekend_home_1');
    await down(tester, 620);
    await shoot(tester, 'weekend_home_2');
  });

  testWidgets('a small phone with large text', (tester) async {
    await pumpScreen(
      tester,
      const LongWeekendsScreen(),
      as: 'u-ananya',
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'weekend_small_1');
    await down(tester, 800);
    await shoot(tester, 'weekend_small_2');
    await down(tester, 500);
    await shoot(tester, 'weekend_small_3');
  });
}
