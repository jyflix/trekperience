import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Brings a child in from just below, once. Give siblings rising [order]s and
/// they arrive one after another.
///
/// It is for the opening of a page. A list throws its rows away as they leave
/// the screen and builds them again on the way back, so whatever is built once
/// the page has been scrolled is simply there.
class Ascend extends StatefulWidget {
  const Ascend({
    required this.child,
    this.order = 0,
    this.rise = 26,
    this.duration = const Duration(milliseconds: 620),
    super.key,
  });

  final Widget child;
  final int order;
  final double rise;
  final Duration duration;

  /// Wraps each child with the next order.
  static List<Widget> all(List<Widget> children, {int from = 0, double rise = 26}) => [
    for (final (i, c) in children.indexed) Ascend(order: from + i, rise: rise, child: c),
  ];

  @override
  State<Ascend> createState() => _AscendState();
}

class _AscendState extends State<Ascend> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: widget.duration);
  late final _curve = CurvedAnimation(parent: _controller, curve: Motion.ascend);
  late final _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, .55, curve: Curves.easeOut),
  );
  Timer? _wait;

  /// The scroll positions that have moved.
  static final _moved = Expando<bool>();

  bool get _isScrolledTo {
    var scroll = context.findAncestorStateOfType<ScrollableState>();
    while (scroll != null) {
      final at = scroll.position;
      // A pager that opens at its fourth page has not been scrolled.
      final isAway = at is! PageMetrics && at.hasPixels && at.pixels.abs() > 1;
      if (isAway || at.isScrollingNotifier.value) _moved[at] = true;
      if (_moved[at] ?? false) return true;
      scroll = scroll.context.findAncestorStateOfType<ScrollableState>();
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    if (_isScrolledTo) {
      _controller.value = 1;
      return;
    }
    // Past a screenful, waiting stops being elegant and starts being slow.
    final delay = Duration(milliseconds: 46 * widget.order.clamp(0, 9));
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      _wait = Timer(delay, _controller.forward);
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _curve.dispose();
    _fade.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rise = Motion.reduced(context) ? 0.0 : widget.rise;
    return FadeTransition(
      opacity: _fade,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (_, child) =>
            Transform.translate(offset: Offset(0, rise * (1 - _curve.value)), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Plays once when it scrolls into view. Use it for anything that draws
/// itself: charts, profiles, counters.
class Reveal extends StatefulWidget {
  const Reveal({
    required this.builder,
    this.duration = Motion.grand,
    this.curve = Motion.cross,
    super.key,
  });

  /// Receives progress from 0 to 1.
  final Widget Function(BuildContext context, double t) builder;
  final Duration duration;
  final Curve curve;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: widget.duration);
  late final _curve = CurvedAnimation(parent: _controller, curve: widget.curve);
  ScrollPosition? _position;
  bool _looking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _position?.removeListener(_look);
    _position = Scrollable.maybeOf(context)?.position?..addListener(_look);
    _look();
  }

  /// A scroll is heard before anything has moved, so this waits until it has.
  /// Otherwise one long jump would measure where the child was, hear nothing
  /// more, and leave it blank.
  void _look() {
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _looking = false;
        _check();
      })
      ..ensureVisualUpdate();
  }

  void _check() {
    if (!mounted || _controller.isAnimating || _controller.isCompleted) return;
    if (Motion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.sizeOf(context).height;
    if (top < screen * .92 && top + box.size.height > 0) {
      _controller.forward();
      _position?.removeListener(_look);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_look);
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    builder: (context, _) => widget.builder(context, _curve.value),
  );
}
