import 'dart:async';

import 'phone.dart';

/// Three numbers from a sensor: along x, y and z.
typedef Along = ({double x, double y, double z});

/// Sensors speak of the phone's own right edge and top edge. On a tablet lying on
/// its side the page has turned and its top is another edge, so what they say has
/// to be turned along. Phones stay upright, and there nothing changes.
class ScreenTurn {
  int? _quarters;
  Timer? _glance;

  /// Nothing tells when a page is turned upside down, so this looks now and then.
  static const _every = Duration(seconds: 1);

  void start() {
    _glance?.cancel();
    _look();
    _glance = Timer.periodic(_every, (_) => _look());
  }

  void stop() {
    _glance?.cancel();
    _glance = null;
  }

  /// Whether the phone has said yet how it lies. A moment later than the sensors,
  /// so what comes before is better left out.
  bool get isKnown => _quarters != null;

  /// So far, 0 to 3. 0 until it [isKnown].
  int get quarters => _quarters ?? 0;

  Future<void> _look() async => _quarters = await Phone.quarterTurns();

  /// The same along the page: x to its right, y to its top.
  Along call(double x, double y, double z) => turned(quarters, x, y, z);

  /// The axes of a page on a phone that was given [quarters] turns to the left.
  static Along turned(int quarters, double x, double y, double z) => switch (quarters % 4) {
    1 => (x: -y, y: x, z: z),
    2 => (x: -x, y: -y, z: z),
    3 => (x: y, y: -x, z: z),
    _ => (x: x, y: y, z: z),
  };
}
