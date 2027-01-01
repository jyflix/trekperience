import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/theme/theme.dart';

// Holding the ring sends an SOS, so it has to go off when somebody means it and
// at no other time.

void main() {
  setUpAll(() => Haptics.enabled = false);

  final told = <Hold>[];
  var asked = 0;
  setUp(() {
    told.clear();
    asked = 0;
  });

  Future<List<int>> ring(WidgetTester tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: TrailTheme.day,
        home: Scaffold(
          body: ListView(
            children: [
              const SizedBox(height: 200),
              Center(
                child: HoldToConfirm(
                  onConfirmed: () => calls.add(calls.length),
                  onAsked: () => asked++,
                  onHold: told.add,
                  builder: (_, held) => Text(held == null ? 'SOS' : 'Held'),
                ),
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    return calls;
  }

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('goes off once after three seconds', (tester) async {
    final calls = await ring(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('SOS')));
    await wait(tester, 2900);
    expect(calls, isEmpty);
    await wait(tester, 300);
    expect(calls, hasLength(1));
    await wait(tester, 5000);
    expect(calls, hasLength(1));
    await finger.up();
    expect(told, [Hold.begun, Hold.done], reason: 'lifting the finger afterwards is not giving up');
  });

  testWidgets('not sooner on a phone that plays no animations', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final calls = await ring(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('SOS')));
    await wait(tester, 2900);
    expect(calls, isEmpty);
    await wait(tester, 300);
    expect(calls, hasLength(1));
    await finger.up();
  });

  testWidgets('not after a tap, however short', (tester) async {
    final calls = await ring(tester);
    await tester.tap(find.text('SOS'));
    await wait(tester, 5000);
    expect(calls, isEmpty);
    final finger = await tester.startGesture(tester.getCenter(find.text('SOS')));
    await wait(tester, 2800);
    await finger.up();
    await wait(tester, 5000);
    expect(calls, isEmpty);
    expect(told, [Hold.begun, Hold.givenUp, Hold.begun, Hold.givenUp]);
  });

  testWidgets('a screen reader, which cannot hold, is asked once more', (tester) async {
    final semantics = tester.ensureSemantics();
    final calls = await ring(tester);
    tester.semantics.tap(find.semantics.byLabel('Hold for three seconds'));
    await wait(tester, 4000);
    expect(calls, isEmpty);
    expect(asked, 1);
    semantics.dispose();
  });

  testWidgets('a hand may shake', (tester) async {
    final calls = await ring(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('SOS')));
    for (var i = 0; i < 32; i++) {
      await finger.moveBy(Offset(i.isEven ? 14 : -14, 0));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls, hasLength(1));
    await finger.up();
  });

  testWidgets('a finger may slide about on it, and the page stays where it is', (tester) async {
    final calls = await ring(tester);
    final at = tester.getCenter(find.text('SOS'));
    final finger = await tester.startGesture(at);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -4));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.getCenter(find.text('Held')), at);
    await wait(tester, 1200);
    expect(calls, hasLength(1));
    await finger.up();
  });

  testWidgets('a finger that leaves it gives up, and the words hear of it at once', (tester) async {
    final calls = await ring(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('SOS')));
    await wait(tester, 1000);
    await finger.moveBy(const Offset(0, -190));
    expect(told, [Hold.begun, Hold.givenUp]);
    await tester.pump();
    expect(find.text('SOS'), findsOneWidget);
    await finger.moveBy(const Offset(0, 190));
    await wait(tester, 5000);
    expect(calls, isEmpty);
    await finger.up();
  });

  testWidgets('a second finger or a palm may come and go', (tester) async {
    final calls = await ring(tester);
    final at = tester.getCenter(find.text('SOS'));
    final finger = await tester.startGesture(at);
    await wait(tester, 1000);
    final palm = await tester.startGesture(at + const Offset(40, 50), pointer: 7);
    await wait(tester, 800);
    await palm.up();
    await wait(tester, 1000);
    expect(calls, isEmpty);
    await wait(tester, 400);
    expect(calls, hasLength(1), reason: 'three seconds from the first finger');
    await finger.up();
  });
}
