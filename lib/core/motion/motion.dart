import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Timing for the whole app.
///
/// Everything arrives the way a walker does: quickly at first, then a long
/// settle. Things leave faster than they came.
abstract final class Motion {
  static const quick = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 300);
  static const settle = Duration(milliseconds: 520);
  static const grand = Duration(milliseconds: 1200);

  /// Arriving.
  static const ascend = Cubic(.16, 1, .3, 1);

  /// Leaving.
  static const descend = Cubic(.5, 0, .9, .4);

  /// Travelling between two places on screen.
  static const cross = Cubic(.62, 0, .2, 1);

  /// A press or a landing with a little give.
  static final give = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 420),
    bounce: .32,
  );

  /// True when the system or the person asked for less movement. Nothing may
  /// loop or travel then; fades are fine.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Touch feedback, in one place so it can be switched off.
abstract final class Haptics {
  static bool enabled = true;

  static void tick() => _do(HapticFeedback.selectionClick);
  static void tap() => _do(HapticFeedback.lightImpact);
  static void land() => _do(HapticFeedback.mediumImpact);
  static void strike() => _do(HapticFeedback.heavyImpact);

  static void _do(Future<void> Function() f) {
    if (enabled) f().ignore();
  }
}
