import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/features/trek/trek_detail_screen.dart';

import '../support/app.dart';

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

void main() {
  setUpAll(loadFonts);

  for (final (name, id, who, dark) in [
    ('small1', 'goechala', 'u-ananya', false),
    ('small2', 'double-decker-root-bridge', 'u-ishaan', true),
  ]) {
    testWidgets(name, (tester) async {
      await pumpScreen(
        tester,
        TrekDetailScreen(trekId: id),
        as: who,
        dark: dark,
        size: const Size(320, 640),
        textScale: 1.6,
      );
      await letSettle(tester);
      await shoot(tester, 'trek_${name}_00');
      for (var i = 1; i < 24; i++) {
        await scroll(tester, 340);
        await shoot(tester, 'trek_${name}_${'$i'.padLeft(2, '0')}');
      }
    });
  }
}
