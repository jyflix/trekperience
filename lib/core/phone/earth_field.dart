import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// The magnetic field around the phone in microtesla, along the phone's own
/// axes: x to its right edge, y to its top, z out of the screen.
///
/// The numbers mean nothing until [isSettled]: before that the phone cannot
/// tell its own magnets from the earth, and has to be turned in the air.
typedef EarthField = ({double x, double y, double z, bool isSettled});

/// Follows the earth's field. Errors on a phone without a compass.
///
/// A phone is full of magnets. Android takes them out of the numbers before an
/// app sees them. `sensors_plus` hands over what an iPhone measures as it is, so
/// there the app asks Core Motion itself, in `AppDelegate.swift`.
Stream<EarthField> earthField({Duration every = SensorInterval.uiInterval}) =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
    ? _coreMotion
    : magnetometerEventStream(samplingPeriod: every)
          .map((e) => (x: e.x, y: e.y, z: e.z, isSettled: true));

/// One for however many listen, or the second would silence the first.
final Stream<EarthField> _coreMotion = const EventChannel('trekperience/field')
    .receiveBroadcastStream()
    .map((said) {
      final [x, y, z, settled] = (said as List).cast<num>();
      return (x: x.toDouble(), y: y.toDouble(), z: z.toDouble(), isSettled: settled > 0);
    });
