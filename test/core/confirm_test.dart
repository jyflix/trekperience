import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/theme/theme.dart';

// Holding the ring sends an SOS, so it has to go off when somebody means it and
// at no other time.

void main() {
  setUpAll(() => Haptics.enabled = false);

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
                  child: const Text('SOS'),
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

  testWidgets('not while the page is being scrolled', (tester) async {
    final calls = await ring(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('SOS')));
    for (var i = 0; i < 50; i++) {
      await finger.moveBy(const Offset(0, -4));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls, isEmpty);
    await finger.up();
  });
}
