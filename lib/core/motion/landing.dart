import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Holds back whatever a flying picture would cover until it has landed.
///
/// [builder] gets 0 while the page is still arriving, rising to 1 once it is
/// there, and dropping to 0 as soon as the page starts to leave.
class Landing extends StatefulWidget {
  const Landing({required this.builder, this.enabled = true, super.key});

  final Widget Function(BuildContext context, Animation<double> landed) builder;

  /// When false, everything is simply there from the start.
  final bool enabled;

  @override
  State<Landing> createState() => _LandingState();
}

class _LandingState extends State<Landing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    reverseDuration: const Duration(milliseconds: 90),
  );
  late final _curve = CurvedAnimation(parent: _c, curve: Motion.ascend);
  ModalRoute<dynamic>? _route;
  bool _arrived = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route) {
      _route?.animation?.removeStatusListener(_onRoute);
      _route = route;
      route?.animation?.addStatusListener(_onRoute);
      final there = route?.animation?.isCompleted ?? true;
      if (there || !widget.enabled || Motion.reduced(context)) _c.value = 1;
    }
  }

  void _onRoute(AnimationStatus status) {
    if (!widget.enabled) return;
    // Less motion may also be asked for while the page is on its way.
    if (Motion.reduced(context)) {
      if (status.isCompleted) _c.value = 1;
      return;
    }
    switch (status) {
      // To measure where a hero will land, the page is first laid out unseen
      // and claims to have arrived. This is the real departure. A back gesture
      // that is let go also runs forward, but by then the page has arrived.
      case AnimationStatus.forward when !_arrived:
        _c.value = 0;
      case AnimationStatus.completed:
        _arrived = true;
        _c.forward();
      case AnimationStatus.reverse when !(_route?.popGestureInProgress ?? false):
        _c.reverse();
      default:
    }
  }

  @override
  void dispose() {
    _route?.animation?.removeStatusListener(_onRoute);
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _curve);
}
