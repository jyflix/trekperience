import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, smoothstep;
import 'hill_shape.dart';
import 'spring.dart';

/// The walker on the hill and the eye that follows, on one ticker that sleeps
/// while nothing moves.
class HillMotion extends ChangeNotifier {
  HillMotion(TickerProvider vsync, {required int standing, required int week})
    : walked = standing.toDouble(),
      _goal = standing,
      eye = Spring(38, 11.5, _eyeOn(week)) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool still = false;

  /// Steps up the hill. A fraction is a step being taken.
  double walked;
  int _goal;

  /// What the middle of the picture looks at, along the hill.
  final Spring eye;
  bool _held = false;

  /// For the sky behind, which hardly moves.
  final shift = ValueNotifier(Offset.zero);

  static const _secondsPerStep = .42;

  static double _eyeOn(int week) => HillShape.terraceX(week) + HillShape.terrace * .9;

  /// Starts at the summit and comes down to the week, so that people see where
  /// this goes before they see where they are.
  void open(int week) {
    if (still) return eye.jump(_eyeOn(week));
    eye
      ..value = math.min(HillShape.summitX - 30, _eyeOn(week) + 620)
      ..target = _eyeOn(week);
    _wake();
  }

  void look(int week) => _lookAt(_eyeOn(week));

  void _lookAt(double x) {
    eye.target = x;
    if (still) {
      eye.jump(x);
      _moved();
      return;
    }
    _wake();
  }

  /// A session was ticked, or unticked, and [steps] is where that leads.
  void climb(int steps, {required int week}) {
    if (steps == _goal) return;
    final up = steps > _goal;
    _goal = steps;
    if (still) {
      walked = steps.toDouble();
      _moved();
      return;
    }
    // Look at the one who moves, unless they are in the picture anyway.
    final walker = HillShape.at(steps.toDouble()).dx;
    _lookAt((walker - _eyeOn(week)).abs() < 110 ? _eyeOn(week) : walker);
    up ? Haptics.land() : Haptics.tick();
  }

  // A finger on the hill.

  void hold() => _held = true;

  void drag(double dx) {
    eye.jump((eye.value - dx).clamp(0, HillShape.summitX + 60));
    _moved();
  }

  /// Let go at [speed]. Returns the week that it comes to rest on.
  int letGo(double speed) {
    _held = false;
    final week = HillShape.weekAt(eye.value - speed * .18);
    eye.speed = -speed;
    look(week);
    return week;
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  bool get isWalking => walked != _goal;

  /// How high the walker is off the ground between two steps, 0 to 1.
  double get hop => math.sin((walked - walked.floor()) * math.pi);

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, .1);
    _last = now;
    if (!_held) {
      for (var left = dt; left > 1e-6; left -= 1 / 120) {
        eye.step(math.min(left, 1 / 120));
      }
    }
    if (isWalking) {
      final by = dt / _secondsPerStep;
      walked = walked < _goal
          ? math.min(walked + by, _goal + 0.0)
          : math.max(walked - by, _goal + 0.0);
    }
    if (!isWalking && !_held && (eye.value - eye.target).abs() < .3 && eye.speed.abs() < 1) {
      eye.jump(eye.target);
      _ticker.stop();
    }
    _moved();
  }

  void _moved() {
    shift.value = Offset(1 - 2 * clamp01(eye.value / HillShape.summitX), 0);
    notifyListeners();
  }

  /// Where the walker stands, a step taken gently at both ends.
  Offset get walker {
    final whole = walked.floorToDouble();
    return HillShape.at(whole + smoothstep(0, 1, walked - whole));
  }

  @override
  void dispose() {
    _ticker.dispose();
    shift.dispose();
    super.dispose();
  }
}
