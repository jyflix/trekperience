import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/grow.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/layout.dart';

// The button a page is about stands at its bottom. A message comes up just
// there, and the keyboard as well.

void main() {
  Future<BuildContext> open(WidgetTester tester, Widget dock, {double keyboard = 0}) async {
    late BuildContext page;
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1
      ..viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: TrailTheme.day,
        home: TrailPage(
          title: 'A page',
          bottom: dock,
          children: [
            Builder(
              builder: (context) {
                page = context;
                return const Text('What it says');
              },
            ),
          ],
        ),
      ),
    );
    return page;
  }

  testWidgets('the bar is as high as what stands in it', (tester) async {
    final button = SunButton(label: 'Book it', onPressed: () {});
    await open(tester, button);
    final low = tester.getSize(find.byType(BottomDock)).height;
    expect(low, lessThan(100));

    // These take all the room they can get.
    for (final greedy in [
      Column(children: [button]),
      Grow(
        child: AnimatedSwitcher(
          duration: Duration.zero,
          child: Column(children: [button]),
        ),
      ),
      Row(children: [Expanded(child: button)]),
    ]) {
      await open(tester, greedy);
      expect(tester.getSize(find.byType(BottomDock)).height, low);
      expect(find.text('What it says').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('a message lies above the button, not over it', (tester) async {
    var pressed = 0;
    final page = await open(tester, SunButton(label: 'Book it', onPressed: () => pressed++));
    showToast(page, 'Saved for later', icon: Icons.check_rounded);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(SnackBar)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(BottomDock)).top),
    );
    await tester.tap(find.text('Book it'));
    expect(pressed, 1);
  });

  testWidgets('the keyboard lifts the button', (tester) async {
    await open(tester, SunButton(label: 'Send', onPressed: () {}), keyboard: 300);
    final button = tester.getRect(find.byType(SunButton));
    expect(button.bottom, lessThanOrEqualTo(544));
    expect(button.bottom, greaterThan(500));
  });

  testWidgets('a newer message takes the place of all that wait', (tester) async {
    final page = await open(tester, SunButton(label: 'Book it', onPressed: () {}));
    for (final words in ['One', 'Two', 'Three']) {
      showToast(page, words);
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();
    expect(find.text('Three'), findsOneWidget);
    expect(find.text('Two'), findsNothing);
    // And when it goes, nothing old comes up.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    showToast(page, 'Gone at once');
    await tester.pumpAndSettle();
    dropToasts(ScaffoldMessenger.of(page));
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a message with a way back goes by itself, but not under a screen reader', (
    tester,
  ) async {
    for (final reader in [false, true]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        accessibleNavigation: reader,
      );
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final page = await open(tester, SunButton(label: 'Book it', onPressed: () {}));
      showToast(page, 'Removed', action: 'Undo', onAction: () {});
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), reader ? findsOneWidget : findsNothing);
    }
  });
}
