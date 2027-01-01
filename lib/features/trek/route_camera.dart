import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where over the map the eye is, and how close.
///
/// It is told where to look and goes there the way a bird would: soon, and
/// without a jerk. A finger on the map takes it over until the walker moves
/// again.
class RouteCamera extends ChangeNotifier {
  RouteCamera(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// With reduced motion it is where it should be at once.
  bool still = false;

  Offset _centre = Offset.zero;
  double _zoom = 1;
  Offset _toCentre = Offset.zero;
  double _toZoom = 1;

  /// How quickly it closes in, per second.
  double _pull = 6;

  /// The point of the paper in the middle of the view.
  Offset get centre => _centre;
  double get zoom => _zoom;

  static const closest = 2.4;

  void jump(Offset centre, double zoom) {
    _centre = _toCentre = centre;
    _zoom = _toZoom = zoom;
    notifyListeners();
  }

  void lookAt(Offset centre, {double? zoom, double pull = 6}) {
    _toCentre = centre;
    _toZoom = zoom ?? _toZoom;
    _pull = pull;
    if (still) {
      jump(_toCentre, _toZoom);
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  /// Follows a finger, or two. [focal] is where they are, from the middle of
  /// the view.
  void drag({
    required Offset by,
    required double scale,
    required Offset focal,
    required Rect within,
    required double furthest,
  }) {
    _ticker.stop();
    final zoom = (_zoom * scale).clamp(furthest, closest);
    final centre = _centre - by / _zoom + focal * (1 / _zoom - 1 / zoom);
    jump(
      Offset(
        centre.dx.clamp(within.left, within.right),
        centre.dy.clamp(within.top, within.bottom),
      ),
      zoom,
    );
  }

  void _onTick(Duration elapsed) {
    final dt = math.min(.05, (elapsed - _last).inMicroseconds / 1e6);
    _last = elapsed;
    final k = 1 - math.exp(-dt * _pull);
    // It gets over the place before it is down, so that the place never leaves
    // the view on the way.
    _centre = Offset.lerp(_centre, _toCentre, 1 - math.exp(-dt * _pull * 1.8))!;
    _zoom += (_toZoom - _zoom) * k;
    if ((_centre - _toCentre).distance * _zoom < .15 && (_zoom - _toZoom).abs() < .001) {
      _centre = _toCentre;
      _zoom = _toZoom;
      _ticker.stop();
    }
    notifyListeners();
  }

  Offset toScreen(Offset paper, Size view) => (paper - _centre) * _zoom + view.center(Offset.zero);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
