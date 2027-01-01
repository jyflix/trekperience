import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/motion/travel.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/core/phone/screen_turn.dart';
import 'package:trekperience/domain/sky/turn.dart';
import 'package:trekperience/features/sky/phone_pointer.dart';
import 'package:trekperience/features/trail/compass_sensor.dart';

/// A tablet lies flat, and the top of its page points north. However it was
/// turned for that, the compass and the sky have to say so.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const sensors = 'dev.fluttercommunity.plus/sensors';

  /// The earth's field along the device's own axes, after so many turns to the
  /// left: its top edge points north, west, south, east.
  const fields = [(0.0, 34.0), (34.0, 0.0), (0.0, -34.0), (-34.0, 0.0)];

  void hold(int quarters) {
    final (x, y) = fields[quarters];
    messenger
      ..setMockMethodCallHandler(const MethodChannel('$sensors/method'), (_) async => null)
      ..setMockMethodCallHandler(
        Phone.channel,
        (call) async => call.method == 'quarterTurns' ? quarters : null,
      );
    for (final (name, values) in [
      ('accelerometer', [0.0, 0.0, 9.81]),
      ('magnetometer', [x, y, -29.0]),
      ('gyroscope', null),
    ]) {
      messenger.setMockStreamHandler(
        EventChannel('$sensors/$name'),
        MockStreamHandler.inline(
          onListen: (_, events) async {
            if (values == null) return events.error(code: 'NO_SENSOR');
            for (var i = 0; i < 4; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              events.success([...values, 20000.0 * i]);
            }
          },
        ),
      );
    }
  }

  test('the axes go with the page', () {
    for (final (quarters, (x, y)) in fields.indexed) {
      expect(ScreenTurn.turned(quarters, x, y, 5), (x: 0.0, y: 34.0, z: 5.0));
    }
  });

  test('the compass points north however a tablet is turned', () async {
    for (var quarters = 0; quarters < 4; quarters++) {
      hold(quarters);
      final container = ProviderContainer();
      final reading = await container.read(compassProvider)().skip(1).first;
      // 359.9 is as good as 0.1.
      expect((reading.heading + 180) % 360, closeTo(180, .5), reason: '$quarters turns');
      container.dispose();
      // What this one still has to say is not for the next.
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
  });

  test('so does the night sky', () async {
    final seen = <Way>[];
    for (var quarters = 0; quarters < 4; quarters++) {
      hold(quarters);
      Turn? held;
      final pointer = PhonePointer(
        onMove: (turn, {required steady}) => held = turn ?? held,
        onLost: () {},
      )..start();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      pointer.stop();
      seen.add(held!((x: 0, y: 1, z: 0)));
    }
    for (final way in seen.skip(1)) {
      expect(way.x, closeTo(seen.first.x, .01));
      expect(way.y, closeTo(seen.first.y, .01));
    }
  });

  testWidgets('so does the scenery', (tester) async {
    tester.view
      ..physicalSize = const Size(1194, 834)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Leaning towards the right edge of the page, along the device's own axes.
    const leaning = [(4.0, 0.0), (0.0, -4.0), (-4.0, 0.0), (0.0, 4.0)];
    for (final (quarters, (x, y)) in leaning.indexed) {
      hold(quarters);
      messenger.setMockStreamHandler(
        const EventChannel('$sensors/accelerometer'),
        MockStreamHandler.inline(
          onListen: (_, events) async {
            for (var i = 0; i < 20; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              events.success(i < 5 ? [0.0, 0.0, 9.81, 0.0] : [x, y, 9.0, 0.0]);
            }
          },
        ),
      );
      late ValueListenable<Offset> tilt;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TiltBuilder(
            key: ValueKey(quarters),
            builder: (_, leans) {
              tilt = leans;
              return const SizedBox();
            },
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(tilt.value.dx, greaterThan(.1), reason: '$quarters turns');
      expect(tilt.value.dy, closeTo(0, .001), reason: '$quarters turns');
      // All listeners share one stream, so the next has to begin anew.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
    }
  });
}
