import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Three axes as the phone has them: x to its right, y to its top, z out of
/// the screen.
typedef Axes = ({double x, double y, double z});

/// Which way the phone points, and how strong the field is that says so.
class CompassReading {
  const CompassReading({required this.heading, required this.fieldUt});

  /// Degrees clockwise from magnetic north, 0 to 360.
  final double heading;

  /// In microtesla.
  final double fieldUt;

  /// The earth's own field is between 25 and 65 microtesla. Anything far from
  /// that is a magnet, a car, or a compass that needs calibrating.
  bool get isDisturbed => fieldUt < 18 || fieldUt > 78;
}

/// The heading of a phone held at any tilt, from gravity and the earth's field.
///
/// Flat on a hand its top edge points the way, held up like a camera its back
/// does. The two agree at every tilt in between, so their sum is used, and the
/// heading does not jump as the phone is raised. Null while it is falling, or
/// when the field runs along gravity.
CompassReading? readCompass({required Axes gravity, required Axes field}) {
  final east = _cross(field, gravity);
  final strength = _length(field), pull = _length(gravity);
  final flat = _length(east);
  if (pull < 2 || flat < strength * pull * .05 || flat == 0) return null;
  final north = _cross(gravity, east);
  // North is longer than east by the length of gravity.
  final toEast = (east.y - east.z) * pull;
  final toNorth = north.y - north.z;
  return CompassReading(
    heading: wrap(math.atan2(toEast, toNorth) * 180 / math.pi),
    fieldUt: strength,
  );
}

Axes _cross(Axes a, Axes b) =>
    (x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x);

double _length(Axes a) => math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z);

/// Any angle as 0 to 360.
double wrap(double degrees) => (degrees % 360 + 360) % 360;

/// The short way round from [from] to [to]: minus is left, plus is right, never
/// more than half a turn.
double turnTo(double from, double to) {
  final way = wrap(to - from);
  return way > 180 ? way - 360 : way;
}

/// Calms a heading without ever swinging it the long way round north. [value]
/// runs on past 360 and below 0, so whatever follows it turns the way the phone
/// did.
class SteadyHeading {
  double? _value;

  double? get value => _value;

  /// Moves [share] of the way to [heading].
  double follow(double heading, double share) {
    final now = _value;
    return _value = now == null ? heading : now + turnTo(now, heading) * share;
  }
}

/// The eight directions, in both scripts.
enum Bearing {
  north('North', 'N', 'उत्तर'),
  northEast('North-east', 'NE', 'उत्तर-पूर्व'),
  east('East', 'E', 'पूर्व'),
  southEast('South-east', 'SE', 'दक्षिण-पूर्व'),
  south('South', 'S', 'दक्षिण'),
  southWest('South-west', 'SW', 'दक्षिण-पश्चिम'),
  west('West', 'W', 'पश्चिम'),
  northWest('North-west', 'NW', 'उत्तर-पश्चिम');

  const Bearing(this.label, this.short, this.hindi);

  final String label, short, hindi;

  double get degrees => index * 45;

  /// North, east, south or west.
  bool get isMain => index.isEven;

  static Bearing of(double heading) => values[(wrap(heading) / 45).round() % 8];
}

/// Whole degrees as they are read out: 0 to 359.
int wholeDegrees(double heading) => wrap(heading).round() % 360;

/// The phone's compass. Errors when it has none.
final compassProvider = Provider<Stream<CompassReading> Function()>((ref) => _phoneCompass);

Stream<CompassReading> _phoneCompass() {
  StreamSubscription<AccelerometerEvent>? tilt;
  StreamSubscription<MagnetometerEvent>? magnet;
  Axes? gravity;
  late final StreamController<CompassReading> out;
  out = StreamController(
    onListen: () {
      void fail(Object error) {
        if (!out.isClosed) out.addError(error);
      }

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
        magnet = magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
          final down = gravity;
          if (down == null) return;
          final reading = readCompass(gravity: down, field: (x: e.x, y: e.y, z: e.z));
          if (reading != null) out.add(reading);
        }, onError: fail);
      } on Object catch (error) {
        fail(error);
      }
    },
    onCancel: () {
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
