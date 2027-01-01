import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Scrolling that the app does by itself.
///
/// Flutter's own `animateTo` and `ensureVisible` make everything inside the
/// scrolling page deaf until they arrive, its back button included. These keep
/// listening: a finger stops them and still does what it came for. With less
/// motion they jump.
extension Glide on ScrollController {
  Future<void> glideTo(
    double to, {
    Duration duration = Motion.settle,
    Curve curve = Motion.cross,
  }) async {
    if (hasClients) await _glide(position, to, duration, curve);
  }
}

/// Brings [target] into the part of the nearest scrolling thing that can be
/// seen: [alignment] 0 is its start and 1 its end. Nothing around that moves.
Future<void> glideIntoView(
  BuildContext target, {
  double alignment = 0,
  ScrollPositionAlignmentPolicy policy = ScrollPositionAlignmentPolicy.explicit,
  Duration duration = Motion.settle,
  Curve curve = Motion.cross,
}) async {
  final position = Scrollable.maybeOf(target)?.position;
  final object = target.findRenderObject();
  final viewport = object == null ? null : RenderAbstractViewport.maybeOf(object);
  if (position == null || object == null || viewport == null) return;
  double revealed(double at) => viewport.getOffsetToReveal(object, at).offset;
  final to = switch (policy) {
    ScrollPositionAlignmentPolicy.explicit => revealed(alignment),
    ScrollPositionAlignmentPolicy.keepVisibleAtEnd => revealed(
      1,
    ).clamp(position.pixels, double.infinity),
    ScrollPositionAlignmentPolicy.keepVisibleAtStart => revealed(
      0,
    ).clamp(double.negativeInfinity, position.pixels),
  };
  await _glide(position, to, duration, curve);
}

Future<void> _glide(ScrollPosition position, double to, Duration duration, Curve curve) async {
  final end = to.clamp(position.minScrollExtent, position.maxScrollExtent);
  if ((end - position.pixels).abs() < .5) return;
  if (duration == Duration.zero || Motion.reduced(position.context.storageContext)) {
    return position.jumpTo(end);
  }
  if (position case final ScrollActivityDelegate delegate) {
    final glide = _GlideActivity(
      delegate,
      from: position.pixels,
      to: end,
      duration: duration,
      curve: curve,
      vsync: position.context.vsync,
    );
    position.beginActivity(glide);
    return glide.done;
  }
  return position.animateTo(end, duration: duration, curve: curve);
}

class _GlideActivity extends DrivenScrollActivity {
  _GlideActivity(
    super.delegate, {
    required super.from,
    required super.to,
    required super.duration,
    required super.curve,
    required super.vsync,
  });

  @override
  bool get shouldIgnorePointer => false;
}
