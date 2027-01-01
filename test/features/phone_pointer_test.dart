import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/sky/turn.dart';
import 'package:trekperience/features/sky/phone_pointer.dart';

import '../support/shot.dart';

void main() {
  testWidgets('an iPhone that has not found north is asked to turn, not given up', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    muteSensors();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final phone = <String, MockStreamHandlerEventSink>{};
    for (final sensor in [
      'dev.fluttercommunity.plus/sensors/accelerometer',
      'trekperience/field',
    ]) {
      messenger.setMockStreamHandler(
        EventChannel(sensor),
        MockStreamHandler.inline(
          onListen: (_, events) {
            phone[sensor] = events;
          },
        ),
      );
    }
    final seen = <(Turn?, bool)>[];
    var lost = 0;
    final pointer = PhonePointer(
      onMove: (held, {required steady}) => seen.add((held, steady)),
      onLost: () => lost++,
    )..start();

    Future<void> say(List<double> field) async {
      phone['dev.fluttercommunity.plus/sensors/accelerometer']!.success([0.0, 9.81, 0.0, 0.0]);
      phone['trekperience/field']!.success(field);
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await say([0, 0, 0, 0]);
    }
    expect(lost, 0);
    expect(seen.last, (null, false));

    for (var i = 0; i < 30; i++) {
      await say([0, -28, 35, 1]);
    }
    expect(seen.last.$1, isNotNull);
    expect(seen.last.$2, isTrue);
    expect(lost, 0);

    pointer.stop();
    debugDefaultTargetPlatformOverride = null;
  });
}
