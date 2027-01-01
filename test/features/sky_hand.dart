import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/sky/turn.dart';

/// A phone in somebody's hand: what its sensors say when its back looks at a
/// place in the sky.
class SkyHand {
  /// [compass] false makes a phone that has none and says so; [silent] one that
  /// never says anything at all.
  SkyHand({this.compass = true, this.silent = false}) {
    _mock('accelerometer');
    _mock('magnetometer');
    _mock('gyroscope');
  }

  final bool compass;
  final bool silent;
  final _out = <String, MockStreamHandlerEventSink>{};
  int _micros = 0;

  /// Which sensors somebody is listening to.
  Set<String> get listening => _out.keys.toSet();

  void _mock(String sensor) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      EventChannel('dev.fluttercommunity.plus/sensors/$sensor'),
      MockStreamHandler.inline(
        onListen: (_, events) {
          _out[sensor] = events;
          if (sensor == 'magnetometer' && !compass) {
            events.error(code: 'NO_SENSOR', message: 'Sensor not found');
          }
        },
        onCancel: (_) {
          _out.remove(sensor);
        },
      ),
    );
  }

  /// Holds the phone upright with its back to [azimuth], [altitude] up, both in
  /// degrees, for [beats] readings. [strength] is that of the field around it.
  Future<void> look(
    WidgetTester tester,
    double azimuth,
    double altitude, {
    int beats = 40,
    double strength = 45,
  }) async {
    final ahead = wayTowards(radians(azimuth), radians(altitude));
    final top = wayTowards(radians(azimuth), radians(altitude + 90));
    final back = ahead * -1;
    final held = Turn(top.cross(back), top, back);
    // In India the field dips down to the north.
    final push = held(const (x: 0, y: 0, z: 9.81));
    final field = held(wayTowards(0, radians(-40)) * strength);
    for (var i = 0; i < beats; i++) {
      _micros += 20000;
      if (!silent) {
        _say('accelerometer', push);
        if (compass) _say('magnetometer', field);
        _say('gyroscope', const (x: 0, y: 0, z: 0));
      }
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  void _say(String sensor, Way way) =>
      _out[sensor]?.success([way.x, way.y, way.z, _micros.toDouble()]);
}
