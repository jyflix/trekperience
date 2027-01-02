import 'package:flutter/widgets.dart';

import '../../core/motion/motion.dart';
import 'sun_clock.dart';

/// The time of day a scene is showing, and everything that moves it: the sun
/// coming up when the page opens, a finger, and the slow way back to now.
///
/// Tells its listeners on every change, often once per frame.
class SunTime extends ChangeNotifier {
  /// [now] is asked each time the light goes home, so that a page left open
  /// for an hour does not drift back to the hour it was opened at.
  SunTime({required TickerProvider vsync, required this._day, required this._now})
    : _clock = _now() {
    _travel = AnimationController(vsync: vsync)
      ..addListener(_onTravel)
      ..addStatusListener(_onTravelStatus);
    _touch = AnimationController(
      vsync: vsync,
      duration: Motion.base,
      reverseDuration: Motion.settle,
    );
  }

  late final AnimationController _travel;
  late final AnimationController _touch;

  SunClock _day;
  final double Function() _now;
  double _clock;
  double _from = 0, _to = 0;
  Curve _curve = Motion.cross;
  bool _held = false;
  bool _opening = false;

  /// How long the light stays where it was put before it drifts home.
  static const _rest = Duration(milliseconds: 2600);

  /// Hours on a watch. Runs past 24 when dragged through midnight.
  double get clock => _clock;

  SunClock get day => _day;

  /// The hour to give a diorama.
  double get painted => _day.painted(_clock);

  String get label => _day.label(_clock);

  /// Whether a finger is on it.
  bool get held => _held;

  /// Whether the first journey has yet to end.
  bool get opening => _opening;

  /// Rises to 1 while someone is moving the time.
  Animation<double> get touch => _touch;

  /// The same hour of another day.
  set day(SunClock day) {
    _day = day;
    notifyListeners();
  }

  /// Goes back to the hour the scene was last seen at, and waits there for
  /// [rise]. A card shows its trek at the scene's own hour, and the page it
  /// grows into has to begin where the card left off.
  void wait({required double paintedHour}) {
    _to = _now();
    _from = SunClock.before(_to, _day.clockAt(paintedHour));
    _clock = _from;
    _opening = true;
    _curve = Motion.cross;
    _travel
      ..stop()
      ..duration = SunClock.journey(_to - _from);
  }

  /// Lets time run on to now, or with [still] it is now.
  void rise({bool still = false}) {
    if (!_opening || _travel.isAnimating) return;
    still ? _travel.value = 1 : _travel.forward(from: 0);
  }

  void grab() {
    _opening = false;
    _travel.stop();
    _held = true;
    _touch.forward();
    Haptics.tick();
    notifyListeners();
  }

  /// Pushes the sun along its path by [share] of the whole way across.
  void push(double share) => set(_day.push(_clock, share));

  /// Goes straight to [clock], ticking at each hour and more firmly when the
  /// sun crosses the horizon.
  void set(double clock) {
    _opening = false;
    final was = _clock;
    _clock = clock;
    if (_day.isDay(was) != _day.isDay(clock)) {
      Haptics.tap();
    } else if (was.floor() != clock.floor()) {
      Haptics.tick();
    }
    notifyListeners();
  }

  /// Lets go. With [home], the light waits a little and then drifts back to
  /// now; with [still] it is simply back after the wait.
  void release({bool home = true, bool still = false}) {
    _held = false;
    _touch.reverse();
    notifyListeners();
    if (!home) return;
    _from = _clock;
    _to = SunClock.nearest(_now(), _clock);
    final whole = _rest + SunClock.journey(_to - _from);
    _curve = Interval(
      _rest.inMilliseconds / whole.inMilliseconds,
      1,
      curve: still ? const Threshold(.5) : Motion.cross,
    );
    _travel
      ..duration = whole
      ..forward(from: 0);
  }

  /// One step on or back, for a button or a screen reader.
  void step({required bool forwards, bool home = true}) {
    _travel.stop();
    set(forwards ? _day.later(_clock) : _day.earlier(_clock));
    release(home: home, still: true);
  }

  void _onTravel() {
    _clock = _from + (_to - _from) * _curve.transform(_travel.value);
    notifyListeners();
  }

  void _onTravelStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_opening) return;
    _opening = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _travel.dispose();
    _touch.dispose();
    super.dispose();
  }
}
