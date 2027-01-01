import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../core/motion/motion.dart';
import '../../domain/sky/pointing.dart';
import '../../domain/sky/sights.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/turn.dart';
import 'sky_map.dart';
import 'sky_view.dart';

/// Everything that moves on the sky screen: where one looks, what the clock
/// says, and how the one glides to the next. The painters listen to it.
///
/// It only ticks while something is under way. An idle sky costs nothing.
class SkyMotion extends ChangeNotifier {
  SkyMotion(TickerProvider vsync, this._night, DateTime opening) {
    _minute = _goal = _trail = _minutesAt(opening);
    _ticker = vsync.createTicker(_tick);
    _sky = SkyMoment(_night.camp, clock);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// No gliding, no run-on, no trails.
  bool still = false;

  // -------------------------------------------------------------- the clock

  SkyNight _night;
  SkyNight get night => _night;

  /// Minutes after sunset: shown now, where the finger is, and where the
  /// trails still begin.
  late double _minute, _goal, _trail;

  late SkyMoment _sky;
  SkyMoment get sky => _sky;

  double _minutesAt(DateTime clock) => clock.difference(_night.sunset).inMilliseconds / 60000;

  DateTime _clockAt(double minute) =>
      _night.sunset.add(Duration(milliseconds: (minute * 60000).round()));

  DateTime get clock => _clockAt(_minute);

  /// Where the finger has put it, which the sky reaches a moment later.
  DateTime get goal => _clockAt(_goal);

  double get _length => _night.length.inMilliseconds / 60000;

  /// 0 at sunset, 1 at sunrise.
  double get share => (_minute / _length).clamp(0.0, 1.0);

  /// How long ago, in minutes, the trails begin. 0 when nothing moves.
  double get trail => _minute - _trail;

  /// The sky [minutes] before the one shown. For the trails.
  Turn starsBefore(double minutes) => SkyMoment(_night.camp, _clockAt(_minute - minutes)).stars;

  void scrubTo(double share) => _aimClock(share.clamp(0.0, 1.0) * _length);

  void goTo(DateTime clock) => _aimClock(_minutesAt(clock));

  void _aimClock(double minute) {
    _goal = minute;
    if (still) {
      _minute = _trail = minute;
      _sky = SkyMoment(_night.camp, clock);
      notifyListeners();
    } else {
      _wake();
    }
  }

  /// Another camp, another night.
  void changeNight(SkyNight night, DateTime clock) {
    _night = night;
    _minute = _goal = _trail = _minutesAt(clock);
    _sky = SkyMoment(night.camp, this.clock);
    notifyListeners();
  }

  // --------------------------------------------------------------- the view

  double _azimuth = math.pi, _altitude = radians(35), _zoom = 1;
  double _spinA = 0, _spinB = 0;
  _Glide? _glide;
  Turn? _held;

  /// What the finger has added to a compass that is out.
  double _nudge = 0;

  static const _lowest = .09, _highest = math.pi / 2 - .01;
  static const double widest = .72, closest = 12;

  double get azimuth => following ? aheadOf(_held!).azimuth + _nudge : _azimuth;
  double get zoom => _zoom;
  bool get following => _held != null;

  /// Where the middle of the view is, from the top of the screen.
  static const _middle = .41;
  double _aim = _middle, _aimGoal = _middle;

  /// Puts the middle of the view at [share] of the height, so that a card does
  /// not cover what it is about. Null puts it back.
  void makeRoom(double? share) {
    _aimGoal = math.min(_middle, share ?? _middle);
    if (still) {
      _aim = _aimGoal;
      notifyListeners();
    } else {
      _wake();
    }
  }

  /// Where one looks now.
  Way get ahead =>
      following ? Turn.aboutZ(_nudge)(aheadOf(_held!)) : wayTowards(_azimuth, _altitude);

  /// Which way on the screen [way] lies from the middle, clockwise from the
  /// top, for somebody who is turning the phone towards it.
  double bearingOf(Way way) {
    final held = _held;
    if (held == null) return 0;
    final on = Turn.aboutZ(_nudge).after(held).back(way);
    return math.atan2(on.x, on.y);
  }

  double _scale(Size size) => math.min(size.width, 460) * .9 * _zoom;

  SkyView view(Size size) {
    final centre = Offset(size.width / 2, size.height * _aim);
    final held = _held;
    if (held != null) {
      return SkyView.held(
        Turn.aboutZ(_nudge).after(held),
        scale: _scale(size),
        centre: centre,
        size: size,
      );
    }
    return SkyView.towards(
      azimuth: _azimuth,
      altitude: _altitude,
      scale: _scale(size),
      centre: centre,
      size: size,
    );
  }

  void lookAt(Way way, {double? zoom}) {
    _azimuth = way.azimuth;
    _altitude = way.altitude.clamp(_lowest, _highest);
    _zoom = zoom ?? _zoom;
    notifyListeners();
  }

  /// The finger moves the sky by [by] points.
  void drag(Offset by, Size size) {
    _glide = null;
    _spinA = _spinB = 0;
    final scale = _scale(size);
    if (following) {
      _nudge -= by.dx / scale;
    } else {
      // Near the top of the sky a finger's width is a large part of the circle.
      _azimuth -= by.dx / scale / math.max(.25, math.cos(_altitude));
      _altitude = (_altitude + by.dy / scale).clamp(_lowest, _highest);
    }
    notifyListeners();
  }

  void pinch(double zoom) {
    _glide = null;
    _zoom = zoom.clamp(widest, closest);
    notifyListeners();
  }

  /// The finger lets go at [velocity], in points a second.
  void fling(Offset velocity, Size size) {
    if (still || following) return;
    final scale = _scale(size);
    _spinA = -velocity.dx / scale / math.max(.25, math.cos(_altitude));
    _spinB = velocity.dy / scale;
    _wake();
  }

  void hold() {
    _glide = null;
    _spinA = _spinB = 0;
  }

  /// Follows the phone. Null gives the view back to the finger, looking where
  /// the phone looked last.
  void follow(Turn? held) {
    if (held == null && _held != null) {
      final ahead = aheadOf(_held!);
      _azimuth = ahead.azimuth + _nudge;
      _altitude = ahead.altitude.clamp(_lowest, _highest);
      _nudge = 0;
    }
    _glide = null;
    _held = held;
    notifyListeners();
  }

  // ------------------------------------------------------------- the picked

  Sight? _picked;
  double _drawn = 0;
  Sight? get picked => _picked;

  /// How far the picked figure has been drawn, 0 to 1.
  double get drawn => _drawn;

  void pick(Sight? sight) {
    _picked = sight;
    _drawn = still ? 1 : 0;
    if (sight != null && !following) {
      // Where it will be when the clock has got there.
      final then = _minute == _goal ? _sky : SkyMoment(_night.camp, goal);
      final way = skyGuide.wayTo(sight, then);
      final zoom = sight.zoom > 1 ? sight.zoom : math.min(_zoom, 1.15);
      if (still) {
        lookAt(way, zoom: zoom);
      } else {
        _spinA = _spinB = 0;
        _glide = _Glide(
          fromA: _azimuth,
          byA: turnBetween(_azimuth, way.azimuth),
          fromB: _altitude,
          toB: way.altitude.clamp(_lowest, _highest),
          fromZoom: _zoom,
          toZoom: zoom,
        );
      }
    }
    // Having come close to look, step back again.
    if (sight == null && _zoom > 3 && !following) {
      if (still) {
        _zoom = 1;
      } else {
        _glide = _Glide(
          fromA: _azimuth,
          byA: 0,
          fromB: _altitude,
          toB: _altitude,
          fromZoom: _zoom,
          toZoom: 1,
        );
      }
    }
    notifyListeners();
    if (!still) _wake();
  }

  /// Names come and go softly: how visible each one is now.
  final _shown = <String, double>{};
  Set<String> _wanted = const {};

  double shown(String id) => _shown[id] ?? 0;

  void name(Set<String> ids) {
    if (setEquals(ids, _wanted)) return;
    _wanted = ids;
    if (still) {
      _shown
        ..clear()
        ..addEntries(ids.map((id) => MapEntry(id, 1)));
    } else {
      _wake();
    }
  }

  // --------------------------------------------------------------- the beat

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min(.1, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (dt <= 0) return;
    var busy = false;

    if (_minute != _goal) {
      _minute += (_goal - _minute) * (1 - math.exp(-dt / .09));
      if ((_goal - _minute).abs() < .02) _minute = _goal;
      _sky = SkyMoment(_night.camp, clock);
      busy = true;
    }
    if (_trail != _minute) {
      _trail += (_minute - _trail) * (1 - math.exp(-dt / .42));
      _trail = _trail.clamp(_minute - 75, _minute + 75);
      if ((_trail - _minute).abs() < .15) _trail = _minute;
      busy = true;
    }
    if (_spinA != 0 || _spinB != 0) {
      _azimuth += _spinA * dt;
      _altitude = (_altitude + _spinB * dt).clamp(_lowest, _highest);
      final slow = math.exp(-dt * 3.4);
      _spinA *= slow;
      _spinB *= slow;
      if (_spinA.abs() + _spinB.abs() < .004) _spinA = _spinB = 0;
      busy = true;
    }
    if (_glide case final glide?) {
      glide.time += dt / glide.seconds;
      final t = math.min(1.0, glide.time);
      final k = Motion.cross.transform(t);
      _azimuth = glide.fromA + glide.byA * k;
      _altitude = glide.fromB + (glide.toB - glide.fromB) * k;
      // A long way is easier to follow from a little further back.
      final back = 1 - .22 * math.sin(k * math.pi) * math.min(1, glide.length);
      _zoom = (glide.fromZoom + (glide.toZoom - glide.fromZoom) * k) * back;
      if (t == 1) _glide = null;
      busy = true;
    }
    if (_aim != _aimGoal) {
      _aim += (_aimGoal - _aim) * (1 - math.exp(-dt / .16));
      if ((_aim - _aimGoal).abs() < .0008) _aim = _aimGoal;
      busy = true;
    }
    // The figure waits for the sky to get there.
    if (_picked != null && _drawn < 1 && (_glide == null || _glide!.time > .55)) {
      _drawn = math.min(1, _drawn + dt / .9);
      busy = true;
    } else if (_picked != null && _drawn < 1) {
      busy = true;
    }
    for (final id in {..._shown.keys, ..._wanted}) {
      final goal = _wanted.contains(id) ? 1.0 : 0.0;
      final at = _shown[id] ?? 0;
      if (at == goal) continue;
      final next = goal > at ? math.min(goal, at + dt / .45) : math.max(goal, at - dt / .25);
      next == 0 ? _shown.remove(id) : _shown[id] = next;
      busy = true;
    }

    busy ? notifyListeners() : _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _Glide {
  _Glide({
    required this.fromA,
    required this.byA,
    required this.fromB,
    required this.toB,
    required this.fromZoom,
    required this.toZoom,
  }) : length = math.sqrt(byA * byA + (toB - fromB) * (toB - fromB));

  final double fromA, byA, fromB, toB, fromZoom, toZoom;
  final double length;
  double time = 0;

  late final double seconds = .75 + .35 * math.min(length, 2.4);
}
