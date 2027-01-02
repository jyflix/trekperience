import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/fade.dart';
import 'package:trekperience/core/motion/hold_still.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/motion/quick_taps.dart';
import 'package:trekperience/core/theme/theme.dart';

// The small parts that tell a tap that was meant from one that was not.
void main() {
  setUpAll(() => Haptics.enabled = false);

  final tapped = <String>[];
  setUp(tapped.clear);

  Widget button(String words) => TextButton(
    key: ValueKey(words),
    onPressed: () => tapped.add(words),
    child: SizedBox(width: 200, height: 60, child: Text(words)),
  );

  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: TrailTheme.day,
      home: Scaffold(body: Center(child: child)),
    ),
  );

  Future<void> wait(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('what has just changed holds still first', (tester) async {
    Future<void> list(String first) => show(tester, HoldStill(of: first, child: button(first)));
    final middle = tester.view.physicalSize.center(Offset.zero) / tester.view.devicePixelRatio;
    await list('Ananya');
    await tester.tapAt(middle);
    expect(tapped, ['Ananya'], reason: 'Nothing has changed yet');

    await list('Vikram');
    await wait(tester, 360);
    await tester.tapAt(middle);
    expect(tapped, ['Ananya'], reason: 'The finger was on its way to Ananya');
    await wait(tester, 60);
    await tester.tapAt(middle);
    expect(tapped, ['Ananya', 'Vikram']);
  });

  testWidgets('what has just come holds still when it has to', (tester) async {
    await show(tester, HoldStill(fromTheStart: true, child: button('Next')));
    await tester.tap(find.text('Next'), warnIfMissed: false);
    expect(tapped, isEmpty);
    await wait(tester, 420);
    await tester.tap(find.text('Next'));
    expect(tapped, ['Next']);
  });

  for (final onceThere in [false, true]) {
    final how = onceThere ? 'once it is there' : 'from its first moment';
    testWidgets('what fades in answers $how, and what goes does not', (tester) async {
      Future<void> step(String words) => show(
        tester,
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, fade) => FadeTransition(
            opacity: fade,
            child: AnswersWhileHere(fade, onceThere: onceThere, child: child),
          ),
          // The one that goes lies on top, where a finger would find it first.
          layoutBuilder: (now, before) => Stack(children: [?now, ...before]),
          child: button(words),
        ),
      );
      await step('First');
      await wait(tester, 500);
      await step('Second');
      await wait(tester, 100);
      await tester.tap(find.text('Second'), warnIfMissed: false);
      expect(tapped, onceThere ? isEmpty : ['Second']);
      await wait(tester, 500);
      tapped.clear();
      await tester.tap(find.text('Second'));
      expect(tapped, ['Second']);
    });
  }

  testWidgets('of two quick taps in one place only the first counts', (tester) async {
    await show(tester, const SizedBox());
    final taps = QuickTaps();
    const here = Offset(100, 100), there = Offset(200, 100);
    expect(taps.isFirst(here), isTrue);
    await wait(tester, 200);
    expect(taps.isFirst(here + const Offset(6, 4)), isFalse);
    await wait(tester, 240);
    expect(taps.isFirst(here), isTrue, reason: 'That was no double tap any more');
    await wait(tester, 100);
    expect(taps.isFirst(there), isTrue, reason: 'Somewhere else');
  });

  for (final every in [false, true]) {
    testWidgets('two thumbs in turn are ${every ? 'two taps' : 'one'}', (tester) async {
      var taps = 0;
      await show(
        tester,
        Pressable(
          onTap: () => taps++,
          everyFinger: every,
          child: const SizedBox(width: 200, height: 200),
        ),
      );
      final middle = tester.getCenter(find.byType(Pressable));
      // The second comes down just before the first has gone up.
      final left = await tester.startGesture(middle - const Offset(40, 0), pointer: 7);
      await wait(tester, 80);
      final right = await tester.startGesture(middle + const Offset(40, 0), pointer: 8);
      await wait(tester, 40);
      await left.up();
      await wait(tester, 80);
      await right.up();
      await wait(tester, 200);
      expect(taps, every ? 2 : 1);
    });
  }
}
