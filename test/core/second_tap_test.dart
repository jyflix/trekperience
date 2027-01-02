import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/hold_still.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/motion/second_tap.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/controls.dart';

import '../support/moments.dart';

// Two quick taps are meant for one thing. When it is gone by the second, that
// one is nobody's wish.

void main() {
  setUpAll(() => Haptics.enabled = false);

  /// What has been pressed, in order.
  late List<String> pressed;
  late String page;
  setUp(() {
    pressed = [];
    page = 'start';
  });

  /// A page of one button that leads to the next, a counter and two keys that
  /// stand close together.
  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      theme: TrailTheme.day,
      builder: (_, child) => SecondTap(child: child!),
      home: StatefulBuilder(
        builder: (context, setState) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SunButton(
              label: page == 'start' ? 'Throw it away' : 'Yes, throw it away',
              onPressed: () {
                pressed.add(page);
                setState(() => page = 'sure');
              },
            ),
            const SizedBox(height: 60),
            SunButton(label: 'One more', onPressed: () => pressed.add('one more')),
            const SizedBox(height: 60),
            SizedBox(
              height: 30,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final key in ['7', '8'])
                    GestureDetector(
                      onTap: () => pressed.add(key),
                      child: SizedBox(width: 30, height: 30, child: Text(key)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> tapTwice(WidgetTester tester, Offset first, Offset second, {int apart = 150}) async {
    await tester.tapAt(first);
    await tester.pump(Duration(milliseconds: apart));
    await tester.tapAt(second);
    await tester.pump(const Duration(seconds: 1));
  }

  Offset on(WidgetTester tester, String words) => tester.getCenter(find.text(words));

  for (final apart in [60, 150, 330]) {
    testWidgets('what has taken its place is not pressed $apart ms later', (tester) async {
      await open(tester);
      final at = on(tester, 'Throw it away');
      await tapTwice(tester, at, at + const Offset(9, -4), apart: apart);
      expect(pressed, ['start']);
      // Nobody has to wait for long, though.
      await tester.tap(find.text('Yes, throw it away'));
      expect(pressed, ['start', 'sure']);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a third tap is no better than the second', (tester) async {
    await open(tester);
    final at = on(tester, 'Throw it away');
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(pressed, ['start']);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('whoever taps on and on is heard in the end', (tester) async {
    await open(tester);
    final at = on(tester, 'Throw it away');
    for (var i = 0; i < 7; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(pressed, ['start', 'sure']);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('whatever is still there counts every tap', (tester) async {
    await open(tester);
    final at = on(tester, 'One more');
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 70));
    }
    expect(pressed, List.filled(5, 'one more'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('two keys beside each other are two wishes', (tester) async {
    await open(tester);
    await tapTwice(tester, on(tester, '7'), on(tester, '8'), apart: 80);
    expect(pressed, ['7', '8']);
  });

  testWidgets('a second finger elsewhere is not held back', (tester) async {
    await open(tester);
    await tapTwice(tester, on(tester, 'Throw it away'), on(tester, 'One more'), apart: 40);
    expect(pressed, ['start', 'one more']);
  });

  testWidgets('a finger that has moved was no tap', (tester) async {
    await open(tester);
    final at = on(tester, 'Throw it away');
    final finger = await tester.startGesture(at - const Offset(0, 120));
    await finger.moveTo(at);
    await finger.up();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(at);
    expect(pressed, ['start']);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a thumb that scrolls on from there does scroll', (tester) async {
    final list = ScrollController();
    addTearDown(list.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: TrailTheme.day,
        builder: (_, child) => SecondTap(child: child!),
        home: StatefulBuilder(
          builder: (_, setState) => ListView(
            controller: list,
            children: [
              const SizedBox(height: 300),
              SunButton(label: page, onPressed: () => setState(() => page = 'picked')),
              const SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    final at = on(tester, 'start');
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.dragFrom(at, const Offset(0, -160));
    expect(list.offset, greaterThan(120), reason: 'Only the tap is lost, and not the finger');
    await tester.pump(const Duration(seconds: 1));
  });

  for (final apart in [90, 160, 250]) {
    testWidgets('a page is turned to the end, with a second tap $apart ms later', (tester) async {
      final pages = PageController();
      addTearDown(pages.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: TrailTheme.day,
          builder: (_, child) => SecondTap(child: child!),
          home: PageView(
            controller: pages,
            children: [
              for (final page in ['One', 'Two', 'Three'])
                Center(
                  child: SunButton(
                    label: page,
                    onPressed: () => pages.nextPage(
                      duration: const Duration(milliseconds: 560),
                      curve: Curves.easeInOut,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      await pressTwice(tester, on(tester, 'One'), pause: apart);
      await frames(tester, 1600);
      expect(pages.page, 1);
    });
  }

  for (final again in [200, 300, 400]) {
    testWidgets('a tap on something asleep is no first one: again after $again ms', (tester) async {
      var moved = 0;
      late StateSetter set;
      await tester.pumpWidget(
        MaterialApp(
          theme: TrailTheme.day,
          builder: (_, child) => SecondTap(child: child!),
          home: Center(
            child: StatefulBuilder(
              builder: (_, setState) {
                set = setState;
                return HoldStill(
                  of: moved,
                  child: SunButton(label: 'Found', onPressed: () => pressed.add('found')),
                );
              },
            ),
          ),
        ),
      );
      final at = on(tester, 'Found');
      set(() => moved++);
      await frames(tester, 300);
      await press(tester, at);
      expect(pressed, isEmpty, reason: 'It has only just moved');
      await frames(tester, again);
      await press(tester, at);
      await frames(tester, 1000);
      expect(pressed, ['found'], reason: 'It stands still, and they have waited');
    });
  }

  testWidgets('a screen reader is never held back', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    tester.semantics.tap(find.semantics.byLabel('Throw it away'));
    await tester.pump(const Duration(milliseconds: 50));
    tester.semantics.tap(find.semantics.byLabel('Yes, throw it away'));
    await tester.pump(const Duration(seconds: 1));
    expect(pressed, ['start', 'sure']);
    semantics.dispose();
  });

  group('a button that has to be held', () {
    /// It opens a sheet with another button just where it was.
    Future<void> open(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        theme: TrailTheme.day,
        builder: (_, child) => SecondTap(child: child!),
        home: Align(
          alignment: Alignment.bottomCenter,
          child: Builder(
            builder: (context) => HoldToConfirm(
              onAsked: () {},
              hold: const Duration(seconds: 1),
              onConfirmed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => SizedBox(
                  height: 232,
                  child: Center(
                    child: SunButton(label: 'End it', onPressed: () => pressed.add('ended')),
                  ),
                ),
              ),
              builder: (_, held) => Text(held == null ? 'Hold' : 'Held'),
            ),
          ),
        ),
      ),
    );

    Future<void> wait(WidgetTester tester, int ms) async {
      for (var gone = 0; gone < ms; gone += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets('is not pressed by what comes up under it', (tester) async {
      for (final (lifted, again) in [(200, 60), (300, 150), (40, 280)]) {
        await open(tester);
        final at = on(tester, 'Hold');
        final finger = await tester.startGesture(at);
        await wait(tester, 1000 + lifted);
        await finger.up();
        await wait(tester, again);
        await tester.tapAt(at);
        await wait(tester, 800);
        expect(pressed, isEmpty, reason: 'lifted after $lifted ms, and again $again ms later');
        await tester.tap(find.text('End it'));
        expect(pressed, ['ended']);
        pressed.clear();
        await tester.pumpWidget(const SizedBox());
        await wait(tester, 1000);
      }
    });

    testWidgets('can be held right after the tap that led to it', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: TrailTheme.day,
          builder: (_, child) => SecondTap(child: child!),
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) => page == 'start'
                  ? SunButton(label: 'SOS', onPressed: () => setState(() => page = 'ring'))
                  : HoldToConfirm(
                      onAsked: () {},
                      onConfirmed: () => calls++,
                      builder: (_, _) => const Text('Hold'),
                    ),
            ),
          ),
        ),
      );
      final at = on(tester, 'SOS');
      await tester.tapAt(at);
      await wait(tester, 60);
      final finger = await tester.startGesture(at);
      await wait(tester, 3200);
      expect(calls, 1);
      await finger.up();
      await wait(tester, 1000);
    });
  });
}
