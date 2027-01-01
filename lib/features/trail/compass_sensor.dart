import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/phone/earth_field.dart';
import '../../core/phone/screen_turn.dart';
import 'compass_maths.dart';

/// The phone's compass. Errors when it has none.
final compassProvider = Provider<Stream<CompassReading> Function()>((ref) => _phoneCompass);

Stream<CompassReading> _phoneCompass() {
  StreamSubscription<AccelerometerEvent>? tilt;
  StreamSubscription<EarthField>? magnet;
  Axes? gravity;
  final turn = ScreenTurn();
  late final StreamController<CompassReading> out;
  out = StreamController(
    onListen: () {
      void fail(Object error) {
        if (!out.isClosed) out.addError(error);
      }

      turn.start();
      try {
        tilt = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
          final was = gravity ?? (x: e.x, y: e.y, z: e.z);
          // Steps and shakes are not gravity.
          gravity = (
            x: was.x + (e.x - was.x) * .25,
            y: was.y + (e.y - was.y) * .25,
            z: was.z + (e.z - was.z) * .25,
          );
        }, onError: fail);
        magnet = earthField().listen((field) {
          if (!field.isSettled) {
            return out.add(const CompassReading(heading: 0, fieldUt: 0, isSettled: false));
          }
          final down = gravity;
          if (down == null || !turn.isKnown) return;
          final reading = readCompass(
            gravity: turn(down.x, down.y, down.z),
            field: turn(field.x, field.y, field.z),
          );
          if (reading != null) out.add(reading);
        }, onError: fail);
      } on Object catch (error) {
        fail(error);
      }
    },
    onCancel: () {
      turn.stop();
      tilt?.cancel();
      magnet?.cancel();
    },
  );
  return out.stream;
}

/// The direction somebody wants to keep to. It outlives the page, so that a look
/// at the trail does not lose it.
final bearingProvider = NotifierProvider<LockedBearing, double?>(LockedBearing.new);

class LockedBearing extends Notifier<double?> {
  @override
  double? build() => null;

  void lock(double heading) => state = wrap(heading);

  void release() => state = null;
}
