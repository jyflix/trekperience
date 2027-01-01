import 'dart:math' as math;

/// The mountain distress signal as a clock: six flashes in one minute, one
/// every ten seconds, then a minute of nothing, over and over.
///
/// Everything follows from the time since it was started, so a screen that was
/// covered for a while picks it up in step.
class SignalBeat {
  const SignalBeat._({
    required this.round,
    required this.flash,
    required this.isLit,
    required this.glow,
    required this.untilNext,
    required this.turn,
  });

  factory SignalBeat.at(Duration since) {
    final into = since.inMicroseconds % _round.inMicroseconds;
    final inCall = into < _call.inMicroseconds;
    final beat = into ~/ every.inMicroseconds;
    final past = into - beat * every.inMicroseconds;
    return SignalBeat._(
      round: since.inMicroseconds ~/ _round.inMicroseconds + 1,
      flash: inCall ? beat + 1 : null,
      isLit: inCall && past < lit.inMicroseconds,
      glow: inCall ? math.max(0, 1 - math.max(0, past / lit.inMicroseconds - 1) / _fade) : 0,
      untilNext: Duration(
        microseconds: inCall && beat < flashes - 1
            ? every.inMicroseconds - past
            : _round.inMicroseconds - into,
      ),
      turn: into / _round.inMicroseconds,
    );
  }

  static const flashes = 6;
  static const every = Duration(seconds: 10);

  /// Long enough to be seen across a valley, and far too slow to flicker.
  static const lit = Duration(seconds: 1);

  /// How long the light takes to die away, in lengths of [lit].
  static const _fade = .5;
  static const _call = Duration(seconds: 60);
  static const _round = Duration(seconds: 120);

  /// Which call this is, from 1.
  final int round;

  /// 1 to 6, or null during the minute of waiting.
  final int? flash;

  /// The torch is on.
  final bool isLit;

  /// How bright the screen is, 0 to 1. It goes out a little softer than the
  /// torch.
  final double glow;

  final Duration untilNext;

  /// Through the two minutes, 0 to 1.
  final double turn;

  bool get isPause => flash == null;

  /// Whole seconds as people count them: never "in 0".
  int get secondsLeft => math.max(1, (untilNext.inMilliseconds / 1000).ceil());
}
