import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Well done, said with two hands: they clap twice, marigold petals fly, and
/// the palms stay together for as long as it stands. Tap again to take it back.
class ShabashButton extends ConsumerStatefulWidget {
  const ShabashButton(this.post, {this.size = 30, super.key});

  final Post post;

  /// Height of the hands.
  final double size;

  @override
  ConsumerState<ShabashButton> createState() => _ShabashButtonState();
}

class _ShabashButtonState extends ConsumerState<ShabashButton> with SingleTickerProviderStateMixin {
  late final _clap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: 1,
  );
  int _throw = 0;

  bool get _said => widget.post.shabash.contains(ref.read(currentUserProvider)?.id);

  void _tap() {
    final saying = !_said;
    final done = attemptDo(
      context,
      () => ref.read(postsProvider.notifier).toggleShabash(widget.post.id),
    );
    if (!done || Motion.reduced(context)) return;
    if (saying) {
      _throw++;
      _clap.forward(from: 0);
      _strikes();
    } else {
      _clap.value = 1;
    }
  }

  /// A beat in the hand for each time the palms meet.
  Future<void> _strikes() async {
    final round = _throw;
    await Future<void>.delayed(_clap.duration! * HandsPainter.first);
    if (!mounted || round != _throw) return;
    Haptics.land();
    await Future<void>.delayed(_clap.duration! * (HandsPainter.second - HandsPainter.first));
    if (mounted && round == _throw) Haptics.tap();
  }

  @override
  void dispose() {
    _clap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final said = widget.post.shabash.contains(
      ref.watch(currentUserProvider.select((user) => user?.id)),
    );
    final count = widget.post.shabashCount;
    final word = Type.smallStrong.copyWith(color: said ? c.ink : c.inkSoft);
    return Pressable(
      onTap: _tap,
      depth: .05,
      selected: said,
      focusRadius: BorderRadius.circular(23),
      label:
          '${said ? 'You said shabash' : 'Say shabash'}, ${Format.plural(count, 'person has', 'people have')}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        // Smaller rather than cut off, where there is very little room.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: said ? 1 : 0),
                duration: Motion.reduced(context) ? Duration.zero : Motion.base,
                curve: Motion.ascend,
                builder: (_, closed, _) => CustomPaint(
                  size: Size(widget.size * 1.16, widget.size),
                  painter: HandsPainter(clap: _clap, closed: closed, round: _throw, palette: c),
                ),
              ),
              SizedBox(width: widget.size * .26),
              Text('Shabash', style: word),
              if (count > 0) ...[
                const SizedBox(width: 6),
                RollingNumber(count, style: Type.figure(widget.size * .54).copyWith(color: c.ink)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Two hands seen edge on. Apart they ask, together they have clapped.
class HandsPainter extends CustomPainter {
  HandsPainter({
    required this.clap,
    required this.closed,
    required this.round,
    required this.palette,
  }) : super(repaint: clap);

  /// Runs once from 0 to 1 for each shabash. Resting at 1.
  final Animation<double> clap;

  /// 0 palms apart, 1 together.
  final double closed;

  /// Which clap this is, so that no two throw the same petals.
  final int round;
  final Palette palette;

  /// When the palms meet, as a share of the whole.
  static const first = .16, second = .36;

  /// How far open the hands are: 1 wide, 0 touching.
  static double openness(double t, double closed) {
    if (t >= 1) return 1 - closed;
    if (t < .08) return lerp(1, 1.5, smoothstep(0, .08, t));
    if (t < first) return lerp(1.5, 0, math.pow((t - .08) / (first - .08), 2).toDouble());
    if (t < second) {
      final u = (t - first) / (second - first);
      return .85 * math.sin(u * math.pi);
    }
    // The last of the movement goes out of the wrists.
    final u = (t - second) / (1 - second);
    return .18 * math.exp(-u * 7) * math.sin(u * 14).abs();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = clap.value;
    final h = size.height;
    final open = openness(t, closed);
    canvas
      ..save()
      ..translate(size.width / 2 - h * .10, h * .98)
      ..scale(h * .86)
      // Held at the angle people clap at, not the one they pray at.
      ..rotate(.20);
    for (final side in const [-1.0, 1.0]) {
      canvas
        ..save()
        ..scale(-side, 1)
        // They turn about the wrists, which also part a little.
        ..translate(-.045 - .09 * open, 0)
        ..rotate(-.32 * open);
      _hand(canvas);
      canvas.restore();
    }
    _ring(canvas, closed * clamp01(1 - open * 5));
    canvas.restore();
    if (t < 1) _petals(canvas, size, t);
  }

  /// The sound of it: three short lines off the fingertips.
  void _ring(Canvas canvas, double loud) {
    if (loud <= 0) return;
    final pen = Paint()
      ..color = (palette.night ? palette.sun : PetalFall.genda.last).withValues(alpha: loud)
      ..strokeWidth = .065
      ..strokeCap = StrokeCap.round;
    for (final angle in const [-.62, 0.0, .62]) {
      final way = Offset(math.sin(angle), -math.cos(angle));
      final from = const Offset(0, -.70) + way * .42;
      canvas.drawLine(from, from + way * .13 * loud, pen);
    }
  }

  static final _palm = Path()
    ..moveTo(-.20, -.20)
    ..cubicTo(-.24, -.42, -.19, -.72, -.055, -.955)
    ..cubicTo(-.02, -1.01, .045, -1, .045, -.94)
    ..lineTo(.045, -.20)
    ..close();

  static final _thumb = Path()
    ..moveTo(-.09, -.20)
    ..cubicTo(-.13, -.34, -.09, -.50, .005, -.60)
    ..cubicTo(.03, -.625, .045, -.60, .045, -.57)
    ..lineTo(.045, -.20)
    ..close();

  static final _sleeve = Path()
    ..addRRect(RRect.fromLTRBR(-.245, -.22, .05, .0, const Radius.circular(.045)));

  void _hand(Canvas canvas) {
    final line = Color.lerp(palette.inkSoft, palette.onSun, closed)!;
    final skin = Color.lerp(palette.sun.withValues(alpha: 0), palette.sun, closed)!;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .056
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = line;
    canvas
      ..drawPath(_palm, Paint()..color = skin)
      ..drawPath(_palm, edge)
      ..drawPath(_thumb, Paint()..color = skin)
      ..drawPath(_thumb, edge)
      ..drawPath(
        _sleeve,
        Paint()..color = Color.lerp(palette.inkSoft, PetalFall.genda.last, closed)!,
      )
      ..drawPath(_sleeve, edge);
  }

  void _petals(Canvas canvas, Size size, double t) {
    final h = size.height;
    final random = math.Random(round * 31 + 7);
    for (var i = 0; i < 22; i++) {
      final late = i >= 14;
      final born = late ? second : first;
      final side = random.nextDouble() * 2 - 1;
      final push = .9 + random.nextDouble() * 1.1;
      final spin = (random.nextDouble() - .5) * 16;
      final tone = PetalFall.genda[i % PetalFall.genda.length];
      final life = .5 + random.nextDouble() * .14;
      final u = (t - born) / life;
      if (u <= 0 || u >= 1) continue;
      // Thrown up, then falling slowly because they weigh nothing.
      final out = 1 - math.pow(1 - u, 2.4);
      final x = side * push * 1.25 * out + math.sin(u * 7 + i) * .07;
      final y = -.62 - push * .85 * math.sin(out * math.pi * .62) + u * u * 1.35;
      canvas
        ..save()
        ..translate(size.width / 2 + x * h, h * (.98 + y))
        ..rotate(spin * u + i)
        // Turning over in the air.
        ..scale(1, .35 + .65 * math.cos(u * 9 + i * 2).abs());
      final r = h * (.10 + (i % 3) * .022);
      canvas
        ..drawPath(
          Path()
            ..moveTo(0, -r)
            ..cubicTo(r * .95, -r * .8, r * .8, r * .7, 0, r)
            ..cubicTo(-r * .8, r * .7, -r * .95, -r * .8, 0, -r)
            ..close(),
          Paint()..color = tone.withValues(alpha: clamp01((1 - u) * 2.6)),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(HandsPainter old) =>
      old.closed != closed || old.round != round || old.palette != palette;
}
