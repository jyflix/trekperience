import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import 'ink_stamp.dart';

/// Lets buttons do to a [PaperStack] what a drag does, and tells them when it
/// has its hands full.
class PaperDesk extends ChangeNotifier {
  _PaperStackState<Object>? _stack;
  bool _busy = false;

  bool get busy => _busy;

  /// Asks for a decision on the top paper and plays it out.
  void decide({required bool yes}) => _stack?._decide(yes: yes);

  /// Puts the top paper under the others, undecided.
  void putUnder() => _stack?._putUnder();

  void _work(bool busy) {
    if (_busy == busy) return;
    _busy = busy;
    notifyListeners();
  }
}

/// A pile of papers, decided one at a time.
///
/// Drag the top one to the right and a stamp comes down over it; to the left,
/// the other stamp. Letting go far enough out asks for the decision. Once
/// [onDecide] has gone through the stamp strikes, the paper is carried off, and
/// the next one is there.
class PaperStack<T extends Object> extends StatefulWidget {
  const PaperStack({
    required this.desk,
    required this.papers,
    required this.idOf,
    required this.builder,
    required this.onDecide,
    required this.onPutUnder,
    required this.onEmpty,
    required this.foot,
    super.key,
  });

  final PaperDesk desk;

  /// The top one first.
  final List<T> papers;
  final String Function(T paper) idOf;

  /// Draws a paper. It has to scroll with the controller it is given, so that
  /// it can be turned back to its first lines before it is stamped.
  final Widget Function(BuildContext context, T paper, ScrollController scroll) builder;

  /// Carries the decision out. False when it did not go through, or the admin
  /// changed their mind.
  final Future<bool> Function(T paper, {required bool yes}) onDecide;

  /// The top paper has to come last in [papers] from now on.
  final ValueChanged<T> onPutUnder;

  /// The last paper has been carried off.
  final VoidCallback onEmpty;

  /// The small line on the stamp.
  final String foot;

  @override
  State<PaperStack<T>> createState() => _PaperStackState<T>();
}

class _PaperStackState<T extends Object> extends State<PaperStack<T>>
    with TickerProviderStateMixin {
  /// How far the top paper has been moved sideways.
  late final _x = AnimationController.unbounded(vsync: this, value: 0);

  /// How close the stamp is: 0 out of sight, [_near] held over the paper, 1 on
  /// it.
  late final _stamp = AnimationController(vsync: this);

  /// The stamp being lifted off again, leaving its print.
  late final _lifted = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// The paper giving way under the stamp.
  late final _thud = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  /// The top paper on its way down and under the pile.
  late final _under = AnimationController(vsync: this, duration: Motion.base);

  /// So that a paper keeps its place and its drawings when it moves to the top.
  final _keys = <String, GlobalKey>{};
  final _scrolls = <String, ScrollController>{};

  static const _near = .7;

  bool _yes = true;
  bool _busy = false;
  bool _armed = false;

  /// The finger was taken away, by a call or when they go back. That ends the drag
  /// as well, and has not decided anything. (Two fingers on a trackpad are never
  /// lifted, as far as Flutter tells.)
  bool _isTaken = false;

  /// The paper that is being decided. The store lets go of it before it has
  /// left the desk.
  T? _leaving;
  double _width = 360;

  double get _mark => _width * .32;

  @override
  void initState() {
    super.initState();
    widget.desk._stack = this;
  }

  @override
  void dispose() {
    if (widget.desk._stack == this) {
      // Whatever was still moving will not come to an end any more. Nobody is told:
      // nothing may be built again while this is being taken down.
      widget.desk
        .._stack = null
        .._busy = false;
    }
    _x.dispose();
    _stamp.dispose();
    _lifted.dispose();
    _thud.dispose();
    _under.dispose();
    for (final scroll in _scrolls.values) {
      scroll.dispose();
    }
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    if (_busy) return;
    _x.value += d.primaryDelta!;
    final reach = clamp01(_x.value.abs() / _mark);
    final yes = _x.value > 0;
    if (yes != _yes) setState(() => _yes = yes);
    _stamp.value = reach * _near;
    if ((reach >= 1) != _armed) {
      _armed = reach >= 1;
      if (_armed) Haptics.tap();
    }
  }

  void _drop(DragEndDetails d) {
    if (_busy) return;
    final v = d.primaryVelocity ?? 0;
    final thrown = v.abs() > 900 && v.sign == _x.value.sign && _x.value.abs() > 40;
    _armed = false;
    if (!_isTaken && (_x.value.abs() >= _mark || thrown)) {
      _decide(yes: _x.value > 0);
    } else {
      _settle(v);
      _putAway();
    }
  }

  void _settle([double velocity = 0]) =>
      _x.animateWith(SpringSimulation(Motion.give, _x.value, 0, velocity));

  void _putAway() => _stamp.animateTo(0, duration: Motion.base, curve: Curves.easeOut);

  Future<void> _decide({required bool yes}) async {
    final paper = widget.papers.firstOrNull;
    if (_busy || paper == null) return;
    setState(() {
      _busy = true;
      _yes = yes;
      _leaving = paper;
    });
    final desk = widget.desk.._work(true);
    _settle();
    _stamp.animateTo(_near, duration: Motion.base, curve: Motion.ascend);
    try {
      if (await widget.onDecide(paper, yes: yes)) {
        if (mounted) await _strike(paper, yes: yes);
      } else if (mounted) {
        _putAway();
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _leaving = null;
        });
        if (widget.papers.isEmpty) widget.onEmpty();
      }
      if (desk._stack == this) desk._work(false);
    }
  }

  /// It slides off the near edge of the desk and is at the bottom of the pile.
  Future<void> _putUnder() async {
    if (_busy || widget.papers.length < 2) return;
    final paper = widget.papers.first;
    final desk = widget.desk.._work(true);
    _busy = true;
    Haptics.tap();
    if (!Motion.reduced(context)) await _under.animateTo(1, curve: Motion.descend);
    _busy = false;
    if (mounted) {
      widget.onPutUnder(paper);
      _under.value = 0;
    }
    if (desk._stack == this) desk._work(false);
  }

  /// Down comes the stamp, and off goes the paper.
  Future<void> _strike(T paper, {required bool yes}) async {
    final still = Motion.reduced(context);
    final scroll = _scrolls[widget.idOf(paper)];
    await scroll?.glideTo(0, duration: Motion.base);
    if (!mounted) return;
    await _stamp.animateTo(
      1,
      duration: still ? Motion.base : const Duration(milliseconds: 130),
      curve: Curves.easeIn,
    );
    if (!mounted) return;
    Haptics.strike();
    still ? _lifted.value = 1 : _lifted.forward(from: 0);
    if (!still) _thud.forward(from: 0);
    // Long enough to read the print, and for a new cap to be painted.
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    if (!mounted) return;
    if (!still) {
      await _x.animateTo(
        (yes ? 1 : -1) * _width * 1.35,
        duration: const Duration(milliseconds: 380),
        curve: Motion.descend,
      );
      if (!mounted) return;
    }
    _x.value = 0;
    _stamp.value = 0;
    _lifted.value = 0;
  }

  Widget _paper(T paper) {
    final id = widget.idOf(paper);
    final scroll = _scrolls[id] ??= ScrollController();
    return KeyedSubtree(
      key: _keys[id] ??= GlobalKey(),
      child: RepaintBoundary(child: widget.builder(context, paper, scroll)),
    );
  }

  /// Papers that have left take their controllers with them, once nothing is
  /// attached to those any more.
  void _tidy(Set<String> ids) {
    _keys.removeWhere((id, _) => !ids.contains(id));
    final gone = [
      for (final MapEntry(key: id, value: scroll) in _scrolls.entries)
        if (!ids.contains(id) && !scroll.hasClients) id,
    ];
    for (final id in gone) {
      _scrolls.remove(id)!.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final leaving = _leaving;
    final papers = [
      ?leaving,
      for (final paper in widget.papers)
        if (leaving == null || widget.idOf(paper) != widget.idOf(leaving)) paper,
    ];
    if (papers.isEmpty) return const SizedBox.expand();
    _tidy({for (final paper in papers) widget.idOf(paper)});

    // Made once per change, so that a drag moves the papers without building
    // them again.
    final front = _paper(papers.first);
    final next = papers.length < 2
        ? null
        : ExcludeSemantics(child: IgnorePointer(child: _paper(papers[1])));
    final print = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Transform.rotate(
          angle: _tilt,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: InkStamp(approved: _yes, foot: widget.foot),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        return Listener(
          onPointerDown: (_) => _isTaken = false,
          onPointerPanZoomStart: (_) => _isTaken = false,
          onPointerCancel: (_) => _isTaken = true,
          child: GestureDetector(
            onHorizontalDragUpdate: _drag,
            onHorizontalDragEnd: _drop,
            child: AnimatedBuilder(
              animation: Listenable.merge([_x, _stamp, _lifted, _thud, _under]),
              builder: (context, _) {
                // How far the next paper has come to the top of the pile.
                final away = math.max(clamp01(_x.value.abs() / (_width * 1.1)), _under.value);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = math.min(papers.length - 1, 3); i > 1; i--)
                      _Lying(depth: i - away, child: const SizedBox.expand()),
                    if (next != null) _Lying(depth: 1 - away, child: next),
                    _OnTop(
                      x: _x.value,
                      down: _under.value,
                      turn: _x.value / _width * .16,
                      give: math.sin(_thud.value * math.pi) * (1 - _thud.value),
                      children: [
                        PaperSheet(child: front),
                        if (_stamp.value >= 1) IgnorePointer(child: print),
                      ],
                    ),
                    if (_stamp.value > 0 && _lifted.value < 1)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: _InHand(
                            approved: _yes,
                            near: clamp01(_stamp.value / _near),
                            fall: clamp01((_stamp.value - _near) / (1 - _near)),
                            lifted: _lifted.value,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// The paper in hand, with whatever is above it.
class _OnTop extends StatelessWidget {
  const _OnTop({
    required this.x,
    required this.down,
    required this.turn,
    required this.give,
    required this.children,
  });

  final double x;

  /// How far it is on its way under the pile, 0-1.
  final double down;
  final double turn;

  /// How far it yields to the stamp, 0-1.
  final double give;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: FractionalTranslation(
      translation: Offset(0, down * .5),
      child: Opacity(
        opacity: 1 - down,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..translateByDouble(x, give * 9, 0, 1)
            ..rotateZ(turn)
            ..scaleByDouble(1 - give * .03, 1 - give * .03, 1, 1),
          child: Stack(fit: StackFit.expand, children: children),
        ),
      ),
    ),
  );
}

/// How crooked the stamp comes down.
const _tilt = -.13;

/// The stamp in the admin's hand. It stays over the middle of the desk while
/// the paper is moved about under it.
class _InHand extends StatelessWidget {
  const _InHand({
    required this.approved,
    required this.near,
    required this.fall,
    required this.lifted,
  });

  final bool approved;

  /// From out of reach to held over the paper.
  final double near;

  /// From there on to the paper.
  final double fall;

  /// And off again.
  final double lifted;

  @override
  Widget build(BuildContext context) {
    final still = Motion.reduced(context);
    final up = Curves.easeOut.transform(lifted);
    final height = still ? 0.0 : lerp(1, 0, fall) + up;
    return Opacity(
      opacity: clamp01(near * 1.6) * (1 - clamp01(lifted * 1.7 - .7)),
      child: Transform.translate(
        offset: still
            ? Offset.zero
            : Offset(up * 76, lerp(-90, -34, near) * lerp(1, 0, fall) - 190 * up),
        child: Transform.rotate(
          angle: _tilt * (still ? 1 : fall),
          child: Transform.scale(
            scale: 1 + .13 * height,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: StampBlock(approved: approved, height: height),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A paper further down. [depth] 0 is the top.
class _Lying extends StatelessWidget {
  const _Lying({required this.depth, required this.child});

  final double depth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = math.max(0.0, depth);
    // Each lies a little askew, alternately left and right.
    final lean = math.cos(d * math.pi) * .011 * math.min(1, d);
    return Positioned.fill(
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..translateByDouble(0, -7.0 * d, 0, 1)
          ..rotateZ(lean)
          ..scaleByDouble(1 - .022 * d, 1, 1, 1),
        child: PaperSheet(shade: d, child: child),
      ),
    );
  }
}

/// One sheet of paper.
class PaperSheet extends StatelessWidget {
  const PaperSheet({required this.child, this.shade = 0, super.key});

  final Widget child;

  /// How many sheets lie on top of it.
  final double shade;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(c.surface, c.sunken, clamp01(shade * .34)),
        borderRadius: const BorderRadius.all(Radius.circular(9)),
        border: Border.all(color: c.line, width: 1.2),
      ),
      child: ClipRRect(borderRadius: const BorderRadius.all(Radius.circular(8)), child: child),
    );
  }
}
