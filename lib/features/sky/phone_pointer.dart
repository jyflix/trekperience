import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

import '../../core/phone/earth_field.dart';
import '../../core/phone/screen_turn.dart';
import '../../domain/sky/pointing.dart';
import '../../domain/sky/turn.dart';

/// Reads the phone's sensors and says how it is held, for as long as it runs.
class PhonePointer {
  PhonePointer({required this.onMove, required this.onLost});

  /// How the phone is held now, and whether its compass can be believed. Null
  /// while the compass has not found north yet.
  final void Function(Turn? held, {required bool steady}) onMove;

  /// This phone cannot tell where it points.
  final void Function() onLost;

  final _hand = SteadyHand();
  final _turn = ScreenTurn();
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _patience;
  // Along the phone's own edges, until they are used.
  Way? _push;
  Way? _field;
  int _quarters = 0;
  DateTime? _stepped;
  bool _spins = false, _answers = false;
  int _doubts = 0;

  /// The earth's field in India is 38 to 53 microtesla. Some room either side.
  static const _weakest = 28.0, _strongest = 66.0;

  /// How long to wait for a first word from the compass.
  static const patience = Duration(milliseconds: 2500);

  bool get isOn => _subs.isNotEmpty;

  void start() {
    if (isOn) return;
    _hand.held = null;
    _push = _field = _stepped = null;
    _spins = _answers = false;
    _turn.start();
    const often = SensorInterval.gameInterval;
    void fail(Object _) => _lose();
    _subs
      ..add(
        accelerometerEventStream(samplingPeriod: often).listen((e) {
          _push = (x: e.x, y: e.y, z: e.z);
          if (!_spins) _step(e.timestamp, null);
        }, onError: fail),
      )
      ..add(
        earthField(every: often).listen((e) {
          _answers = true;
          if (!e.isSettled) {
            _doubts++;
            if (_hand.held == null) onMove(null, steady: false);
            return;
          }
          final field = (x: e.x, y: e.y, z: e.z);
          _field = field;
          final isEarth = field.length > _weakest && field.length < _strongest;
          _doubts = isEarth ? 0 : _doubts + 1;
        }, onError: fail),
      )
      ..add(
        gyroscopeEventStream(samplingPeriod: often).listen(
          (e) {
            _spins = true;
            _step(e.timestamp, (x: e.x, y: e.y, z: e.z));
          },
          // Many phones have none. The other two manage, a little slower.
          onError: (_) => _spins = false,
        ),
      );
    _patience = Timer(patience, () {
      if (!_answers || _push == null) _lose();
    });
  }

  void stop() {
    _patience?.cancel();
    _patience = null;
    _turn.stop();
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
  }

  void _lose() {
    if (!isOn) return;
    stop();
    onLost();
  }

  void _step(DateTime at, Way? spin) {
    final push = _push, field = _field;
    if (push == null || field == null) return;
    if (_turn.quarters != _quarters) {
      _quarters = _turn.quarters;
      // The page has turned, not the phone under it: nothing to sweep across.
      _hand.held = null;
    }
    Way along(Way way) => _turn(way.x, way.y, way.z);
    final since = _stepped;
    _stepped = at;
    final seconds = since == null ? .02 : at.difference(since).inMicroseconds / 1e6;
    _hand.step(
      seconds.clamp(0.0, .2),
      spin: spin == null ? null : along(spin),
      measured: heldBy(push: along(push), field: along(field)),
    );
    if (_hand.held case final held?) onMove(held, steady: _doubts < 25);
  }
}
