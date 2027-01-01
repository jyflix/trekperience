import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/phone/earth_field.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const own = EventChannel('trekperience/field');
  const plugin = EventChannel('dev.fluttercommunity.plus/sensors/magnetometer');

  setUp(() {
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
        (_) async => null,
      )
      ..setMockStreamHandler(
        plugin,
        MockStreamHandler.inline(onListen: (_, events) => events.success([1.0, 2.0, 3.0, 4.0])),
      );
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger
      ..setMockStreamHandler(own, null)
      ..setMockStreamHandler(plugin, null);
  });

  test('Android has taken out the magnets of the phone already', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await earthField().first, (x: 1.0, y: 2.0, z: 3.0, isSettled: true));
  });

  test('an iPhone is asked itself, once for all who listen', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    late MockStreamHandlerEventSink phone;
    var listened = 0, left = 0;
    messenger.setMockStreamHandler(
      own,
      MockStreamHandler.inline(
        onListen: (_, events) {
          listened++;
          phone = events;
        },
        onCancel: (_) => left++,
      ),
    );
    final heard = <EarthField>[], overheard = <EarthField>[];
    final first = earthField().listen(heard.add);
    final second = earthField().listen(overheard.add);
    await pumpEventQueue();
    phone.success([0.0, 0.0, 0.0, 0.0]);
    await pumpEventQueue();
    expect(heard.single.isSettled, isFalse);
    await second.cancel();
    expect(left, 0);
    phone.success([12.5, -30.0, 28.0, 1.0]);
    await pumpEventQueue();
    expect(heard.last, (x: 12.5, y: -30.0, z: 28.0, isSettled: true));
    expect(overheard, hasLength(1));
    await first.cancel();
    await pumpEventQueue();
    expect((listened, left), (1, 1));
  });

  test('a phone without a compass says so', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockStreamHandler(
      own,
      MockStreamHandler.inline(
        onListen: (_, events) => events.error(code: 'NO_SENSOR', message: 'None'),
      ),
    );
    await expectLater(earthField(), emitsError(isA<PlatformException>()));
  });
}
