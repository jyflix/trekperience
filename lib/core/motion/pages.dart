import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../scenery/noise.dart' show clamp01;
import 'motion.dart';

/// The default way to move between screens: the new one climbs in while the old
/// one sinks a little and dims, as if you had walked up past it.
///
/// Going back follows the platform. On Android the page shrinks under the
/// predictive back gesture; on iOS it slides away with a swipe from the edge.
class AscendPage<T> extends Page<T> {
  const AscendPage({required this.child, super.key, super.name, super.arguments});

  final Widget child;

  bool get _fog => false;

  @override
  Route<T> createRoute(BuildContext context) => _TrailRoute<T>(this);
}

/// For screens that take over completely: SOS, lantern, recap, arrival. They
/// clear out of haze instead of climbing.
class FogPage<T> extends AscendPage<T> {
  const FogPage({required super.child, super.key, super.name, super.arguments});

  @override
  bool get _fog => true;
}

class _TrailRoute<T> extends PageRoute<T> {
  _TrailRoute(AscendPage<T> page) : super(settings: page);

  // A Page can be replaced while its route lives, so always read it fresh.
  AscendPage<T> get _page => settings as AscendPage<T>;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Duration(milliseconds: _page._fog ? 640 : 460);

  @override
  Duration get reverseTransitionDuration => Duration(milliseconds: _page._fog ? 360 : 280);

  @override
  Widget buildPage(BuildContext context, Animation<double> a, Animation<double> b) =>
      Semantics(scopesRoute: true, explicitChildNodes: true, child: _page.child);

  /// The curve the page moves along now, and which way it was going when last
  /// seen.
  Curve _curve = Motion.ascend;
  AnimationStatus _seen = AnimationStatus.dismissed;

  /// A page that is turned round half-way goes back along the curve it came on.
  /// On the other one it would be somewhere else from one frame to the next.
  Curve _curveOf(AnimationStatus now) {
    if (now == _seen) return _curve;
    if (now == AnimationStatus.forward && _seen != AnimationStatus.reverse) {
      _curve = Motion.ascend;
    } else if (now == AnimationStatus.reverse && _seen != AnimationStatus.forward) {
      _curve = Motion.descend;
    }
    _seen = now;
    return _curve;
  }

  // Called on every tick of either animation, so values are read directly
  // rather than wrapped in curved animations that would need disposing.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> a,
    Animation<double> b,
    Widget child,
  ) {
    final page = _withBackGesture(context, child);
    if (Motion.reduced(context)) return FadeTransition(opacity: a, child: page);

    final under = Motion.ascend.transform(clamp01(b.value));
    final curve = _curveOf(a.status);
    if (popGestureInProgress) return _held(context, a.value, b.value, page);

    final t = curve.transform(clamp01(a.value));
    if (_page._fog) {
      return Opacity(
        opacity: clamp01((t - .15) / .7),
        child: Transform.scale(scale: 1.045 - .045 * t, child: page),
      );
    }
    return Opacity(
      opacity: clamp01(t * 1.6) * (1 - .25 * under),
      child: Transform.scale(
        scale: 1 - .035 * under,
        child: FractionalTranslation(
          translation: Offset(0, .10 * (1 - t) - .02 * under),
          child: page,
        ),
      ),
    );
  }

  /// While a finger holds the page, it must track the finger exactly.
  Widget _held(BuildContext context, double a, double b, Widget page) {
    if (b > 0) {
      return Opacity(
        opacity: 1 - .25 * b,
        child: Transform.scale(scale: 1 - .035 * b, child: page),
      );
    }
    final gone = 1 - a;
    if (_swipes(context)) {
      return FractionalTranslation(translation: Offset(gone, 0), child: page);
    }
    return Opacity(
      opacity: clamp01(1 - (gone - .5) * 2),
      child: Transform.scale(
        scale: 1 - .12 * gone,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(math.min(32, gone * 160)),
          child: page,
        ),
      ),
    );
  }

  static bool _swipes(BuildContext context) => Theme.of(context).platform == TargetPlatform.iOS;

  /// While a finger holds the page it lies in other layers than before. Without
  /// this the gesture would be built anew there, and be over as it begins.
  final _gesture = GlobalKey();

  Widget _withBackGesture(BuildContext context, Widget child) => _BackGesture(
    key: _gesture,
    edgeSwipe: _swipes(context),
    route: this,
    enabled: () => popGestureEnabled,
    begin: () => _SwipeBack(navigator!, controller!, () => isCurrent, () => isActive),
    child: child,
  );
}

/// Drives the route's own animation from a horizontal drag.
class _SwipeBack {
  _SwipeBack(this.navigator, this.controller, this.isCurrent, this.isActive) {
    navigator.didStartUserGesture();
  }

  final NavigatorState navigator;
  final AnimationController controller;
  final ValueGetter<bool> isCurrent;
  final ValueGetter<bool> isActive;

  /// Once something else has taken the page away, it goes its own way. The finger
  /// would only stop it half-way, and there it would stay.
  void move(double share) {
    if (isCurrent()) controller.value -= share;
  }

  void end(double velocity) {
    final stay = !isCurrent()
        ? isActive()
        : velocity.abs() >= 1
        ? velocity <= 0
        : controller.value > .5;
    const pace = Duration(milliseconds: 340);
    if (stay) {
      controller.animateTo(1, duration: pace, curve: Motion.ascend);
    } else {
      if (isCurrent()) navigator.pop();
      if (controller.isAnimating) {
        controller.animateBack(0, duration: pace, curve: Motion.ascend);
      }
    }
    if (!controller.isAnimating) {
      navigator.didStopUserGesture();
      return;
    }
    late final AnimationStatusListener done;
    done = (_) {
      navigator.didStopUserGesture();
      controller.removeStatusListener(done);
    };
    controller.addStatusListener(done);
  }
}

class _BackGesture extends StatefulWidget {
  const _BackGesture({
    required this.edgeSwipe,
    required this.route,
    required this.enabled,
    required this.begin,
    required this.child,
    super.key,
  });

  final bool edgeSwipe;
  final PredictiveBackRoute route;
  final ValueGetter<bool> enabled;
  final ValueGetter<_SwipeBack> begin;
  final Widget child;

  @override
  State<_BackGesture> createState() => _BackGestureState();
}

class _BackGestureState extends State<_BackGesture> with WidgetsBindingObserver {
  _SwipeBack? _swipe;
  late final _drag = HorizontalDragGestureRecognizer(debugOwner: this)
    ..onStart = ((_) => _swipe = widget.begin())
    ..onUpdate = ((d) => _swipe?.move(_share(d.primaryDelta ?? 0)))
    ..onEnd = ((d) => _finish(_share(d.velocity.pixelsPerSecond.dx)))
    ..onCancel = (() => _finish(0));

  double _share(double pixels) => pixels / (context.size?.width ?? 1);

  void _finish(double velocity) {
    _swipe?.end(velocity);
    _swipe = null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drag.dispose();
    // Leaving mid-swipe must not leave the navigator believing a finger is
    // still down, or nothing on screen would answer a touch again.
    if (_swipe case final s?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (s.navigator.mounted) s.navigator.didStopUserGesture();
      });
    }
    super.dispose();
  }

  // Android's predictive back.

  @override
  bool handleStartBackGesture(PredictiveBackEvent e) {
    if (e.isButtonEvent || !widget.route.isCurrent || !widget.enabled()) {
      return false;
    }
    widget.route.handleStartBackGesture(progress: 1 - e.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent e) =>
      widget.route.handleUpdateBackGestureProgress(progress: 1 - e.progress);

  @override
  void handleCancelBackGesture() => widget.route.handleCancelBackGesture();

  @override
  void handleCommitBackGesture() => widget.route.handleCommitBackGesture();

  @override
  Widget build(BuildContext context) {
    if (!widget.edgeSwipe) return widget.child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: math.max(22, MediaQuery.paddingOf(context).left),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (e) {
              if (widget.enabled()) _drag.addPointer(e);
            },
          ),
        ),
      ],
    );
  }
}
