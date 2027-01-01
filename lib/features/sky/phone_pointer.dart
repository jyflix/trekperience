import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

import '../../domain/sky/pointing.dart';
import '../../domain/sky/turn.dart';

/// Reads the phone's sensors and says how it is held, for as long as it runs.
class PhonePointer {
  PhonePointer({required this.onMove, required this.onLost});

  /// How the phone is held now, and whether its compass can be believed.
  final void Function(Turn held, {required bool steady}) onMove;

  /// This phone cannot tell where it points.
  final void Function() onLost;

  final _hand = SteadyHand();
  final _care = CompassCare();
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _patience;
  Way? _push;
  Way? _field;
  DateTime? _stepped;
  bool _spins = false;
  int _doubts = 0;

  /// How long to wait for a first word from the compass.
  static const patience = Duration(milliseconds: 2500);

  bool get isOn => _subs.isNotEmpty;

  void start() {
    if (isOn) return;
    _hand.held = null;
    _push = _field = _stepped = null;
    _spins = false;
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
        magnetometerEventStream(samplingPeriod: often).listen((e) {
          _field = _care.clean((x: e.x, y: e.y, z: e.z));
          _doubts = _care.trusted ? 0 : _doubts + 1;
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
      if (_field == null || _push == null) _lose();
    });
  }

  void stop() {
    _patience?.cancel();
    _patience = null;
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
    final since = _stepped;
    _stepped = at;
    final seconds = since == null ? .02 : at.difference(since).inMicroseconds / 1e6;
    _hand.step(
      seconds.clamp(0.0, .2),
      spin: spin,
      measured: heldBy(push: push, field: field),
    );
    if (_hand.held case final held?) onMove(held, steady: _doubts < 25);
  }
}
