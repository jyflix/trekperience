import 'package:flutter/gestures.dart';

/// For a picture that moves when it is tapped. The second half of a quick
/// double tap finds something else under the finger by then, or nothing, and is
/// not meant for that.
class QuickTaps {
  Offset? _last;
  DateTime _since = DateTime(0);

  /// Whether a tap [at] this place stands for itself.
  bool isFirst(Offset at) {
    final now = GestureBinding.instance.samplingClock.now();
    if (_last case final last?
        when (at - last).distance < kTouchSlop * 2 &&
            now.difference(_since) < const Duration(milliseconds: 400)) {
      return false;
    }
    _last = at;
    _since = now;
    return true;
  }
}
