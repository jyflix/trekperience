import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import 'checkpost_painter.dart';
import 'spring.dart';

/// A forest check post across the road: a hut, a striped barrier and someone
/// waiting to go through.
///
/// Every permit that is sorted out lifts the barrier by its share. Once it is
/// fully up the walker goes on to the mountain.
class CheckPost extends StatefulWidget {
  const CheckPost({
    required this.lift,
    required this.open,
    required this.board,
    required this.boardTone,
    required this.light,
    super.key,
  });

  /// 0 down, 1 up.
  final double lift;

  /// Whether the walker may pass.
  final bool open;

  /// What the board hanging from the barrier says.
  final String board;
  final BoardTone boardTone;
  final Light light;

  @override
  State<CheckPost> createState() => _CheckPostState();
}

class _CheckPostState extends State<CheckPost> with SingleTickerProviderStateMixin {
  late final _post = CheckPostMotion(this, lift: widget.lift, open: widget.open);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _post.still = Motion.reduced(context);
  }

  @override
  void didUpdateWidget(CheckPost old) {
    super.didUpdateWidget(old);
    _post.show(lift: widget.lift, open: widget.open);
  }

  @override
  void dispose() {
    _post.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: CheckPostPainter(
          _post,
          light: widget.light,
          board: widget.board,
          tone: widget.boardTone,
        ),
        size: Size.infinite,
      ),
    ),
  );
}

/// The barrier, the board that swings from it and the walker, on one ticker
/// that sleeps when nothing moves.
class CheckPostMotion extends ChangeNotifier {
  CheckPostMotion(TickerProvider vsync, {required double lift, required bool open})
    : _open = open,
      boom = Spring(46, 7.5, lift),
      walked = open ? 1 : 0 {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool still = false;
  bool _open;

  /// 0 down, 1 up. It is a heavy pole: it swings past and settles.
  final Spring boom;

  /// The board hangs from one ring, in radians off the vertical.
  final swing = Spring(58, 3.2);

  /// 0 waiting at the barrier, 1 gone on.
  double walked;
  double stride = 0;

  static const _walkSeconds = 3.4;

  void show({required double lift, required bool open}) {
    if (lift == boom.target && open == _open) return;
    final falls = lift < boom.target;
    boom.target = lift;
    _open = open;
    if (!open && walked > .5) walked = -.35;
    if (still) {
      boom.jump(lift);
      walked = open ? 1 : 0;
      notifyListeners();
      return;
    }
    falls ? Haptics.land() : Haptics.tap();
    swing.speed += falls ? -1.6 : 1.9;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, .1);
    _last = now;
    for (var left = dt; left > 1e-6; left -= 1 / 120) {
      final step = math.min(left, 1 / 120);
      boom.step(step);
      // It rests on its fork at the bottom, and knocks when it lands there.
      if (boom.value < 0) {
        if (boom.speed < -.9) Haptics.tick();
        boom
          ..value = 0
          ..speed = -boom.speed * .28;
      }
      swing.step(step);
      _walk(step);
    }
    if (boom.atRest && swing.atRest && !_walking) _ticker.stop();
    notifyListeners();
  }

  bool get _walking => _open ? walked < 1 : walked < 0;

  void _walk(double dt) {
    if (!_walking || (_open && boom.value < .8 && walked >= 0)) return;
    walked = math.min(walked + dt / _walkSeconds, _open ? 1 : 0);
    stride += dt * 7.5;
  }

  /// Whether the walker is still in the picture.
  bool get isHere => walked < 1;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
