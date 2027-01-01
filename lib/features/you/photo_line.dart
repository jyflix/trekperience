import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import 'photo_print.dart';

/// The photos of a trek, pegged to a line. They swing when the line is pulled,
/// and a new one drops in and takes a while to hang still.
class PhotoLine extends StatefulWidget {
  const PhotoLine({required this.photos, required this.onOpen, required this.onAdd, super.key});

  final List<String> photos;
  final ValueChanged<int> onOpen;

  /// Null for someone who may only look.
  final VoidCallback? onAdd;

  @override
  State<PhotoLine> createState() => _PhotoLineState();
}

/// How one print hangs: its place along the line, how far it is above it while
/// it falls, and how far it has swung. Each with its speed.
class _Hanging {
  _Hanging({required this.x, this.above = 0, this.turning = 0, required this.rhythm});

  double x, xSpeed = 0;
  double above, falling = 0;
  double angle = 0, turning;

  /// Every print has its own weight, so no two swing together for long.
  final double rhythm;

  bool get isStill =>
      xSpeed.abs() < 2 && above.abs() < .4 && angle.abs() < .002 && turning.abs() < .01;
}

class _PhotoLineState extends State<PhotoLine> with SingleTickerProviderStateMixin {
  static const _spacing = PhotoPrint.width + 20;

  final _scroll = ScrollController();
  final _frame = ValueNotifier(0);
  late final _ticker = createTicker(_step);
  final _hanging = <String, _Hanging>{};
  double _lastTime = 0, _lastOffset = 0, _lastSpeed = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_wake);
    for (final (i, photo) in widget.photos.indexed) {
      _hanging[photo] = _Hanging(x: _placeOf(i), rhythm: _rhythmOf(i));
    }
  }

  @override
  void didUpdateWidget(PhotoLine old) {
    super.didUpdateWidget(old);
    final isStill = Motion.reduced(context);
    _hanging.removeWhere((photo, _) => !widget.photos.contains(photo));
    var isNew = false;
    for (final (i, photo) in widget.photos.indexed) {
      final known = _hanging[photo];
      if (known == null) {
        isNew = true;
        _hanging[photo] = _Hanging(
          x: _placeOf(i),
          above: isStill ? 0 : 260 + 50.0 * (i % 4),
          turning: isStill ? 0 : (i.isEven ? 1.4 : -1.4),
          rhythm: _rhythmOf(i),
        );
      } else if (isStill) {
        known.x = _placeOf(i);
      }
    }
    _wake();
    if (isNew && old.photos.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showLatest());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    _frame.dispose();
    super.dispose();
  }

  double _placeOf(int i) => Space.gutter + PhotoPrint.width / 2 + i * _spacing;

  static double _rhythmOf(int i) => 7.2 + (i * 37 % 10) * .16;

  void _showLatest() {
    if (!mounted || !_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    Motion.reduced(context)
        ? _scroll.jumpTo(end)
        : _scroll.animateTo(end, duration: Motion.grand, curve: Motion.ascend);
  }

  void _wake() {
    if (Motion.reduced(context)) {
      _frame.value++;
    } else if (!_ticker.isActive) {
      _lastTime = 0;
      _ticker.start();
    }
  }

  void _step(Duration elapsed) {
    final time = elapsed.inMicroseconds / 1e6;
    final dt = math.min(time - _lastTime, 1 / 30);
    _lastTime = time;
    if (dt <= 0) return;
    final offset = _scroll.hasClients ? _scroll.offset : 0.0;
    final speed = (offset - _lastOffset) / dt;
    // Only a change of speed makes things swing, as on a train.
    final pull = ((speed - _lastSpeed) / dt).clamp(-26000.0, 26000.0);
    _lastOffset = offset;
    _lastSpeed = speed;
    var isStill = speed.abs() < 1;
    for (final (i, photo) in widget.photos.indexed) {
      final print = _hanging[photo]!;
      final stiffness = print.rhythm * print.rhythm;
      print.turning += (-stiffness * math.sin(print.angle) + pull * .0021) * dt;
      print.turning *= math.exp(-1.5 * dt);
      print.angle = (print.angle + print.turning * dt).clamp(-.6, .6);

      final wasAbove = print.above;
      print.falling += (-210 * print.above - 21 * print.falling) * dt;
      print.above += print.falling * dt;
      if (wasAbove > 0 && print.above <= 0) Haptics.tick();

      print.xSpeed += (160 * (_placeOf(i) - print.x) - 22 * print.xSpeed) * dt;
      print.x += print.xSpeed * dt;
      isStill = isStill && print.isStill;
    }
    _frame.value++;
    if (isStill) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    const height = PhotoPrint.height + 46.0;
    final count = widget.photos.length;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _RopePainter(color: c.inkSoft)),
              ),
            ),
            if (widget.photos.isEmpty)
              _Alone(onAdd: widget.onAdd)
            else
              SingleChildScrollView(
                controller: _scroll,
                // They fall in from above the line.
                clipBehavior: Clip.none,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(box.maxWidth, Space.gutter * 2 - 20 + count * _spacing),
                  height: height,
                  child: Flow(
                    clipBehavior: Clip.none,
                    delegate: _Hang(
                      prints: [for (final photo in widget.photos) _hanging[photo]!],
                      scroll: _scroll,
                      screen: box.maxWidth,
                      repaint: _frame,
                    ),
                    children: [
                      for (final (i, photo) in widget.photos.indexed)
                        Pressable(
                          key: ValueKey(photo),
                          onTap: () => widget.onOpen(i),
                          depth: .02,
                          label: 'Photo ${i + 1} of $count',
                          child: Hero(
                            tag: 'journal-$photo',
                            child: PhotoPrint(path: photo, seed: i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Height of the rope at [x]: tied beyond both edges, lowest in the middle.
double _ropeAt(double x, double width) {
  final u = clamp01(x / width);
  return 8 + 13 * 4 * u * (1 - u);
}

class _RopePainter extends CustomPainter {
  const _RopePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rope = Path()..moveTo(0, _ropeAt(0, size.width));
    for (var x = 8.0; x <= size.width + 8; x += 8) {
      rope.lineTo(x, _ropeAt(x, size.width));
    }
    canvas.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RopePainter old) => old.color != color;
}

/// Puts every print on the rope, turned around its peg.
class _Hang extends FlowDelegate {
  _Hang({
    required this.prints,
    required this.scroll,
    required this.screen,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final List<_Hanging> prints;
  final ScrollController scroll;
  final double screen;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(const Size(PhotoPrint.width, PhotoPrint.height));

  @override
  void paintChildren(FlowPaintingContext context) {
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    for (var i = 0; i < context.childCount; i++) {
      final print = prints[i];
      final y = _ropeAt(print.x - offset, screen) - PhotoPrint.peg / 2 - print.above;
      context.paintChild(
        i,
        transform: Matrix4.translationValues(print.x, y, 0)
          ..rotateZ(print.angle)
          ..translateByDouble(-PhotoPrint.width / 2, 0, 0, 1),
      );
    }
  }

  @override
  bool shouldRepaint(_Hang old) => true;
}

/// Nothing on the line yet but the place for the first one.
class _Alone extends StatelessWidget {
  const _Alone({required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return LayoutBuilder(
      builder: (context, box) {
        final x = box.maxWidth / 2;
        return Stack(
          children: [
            Positioned(
              left: x - PhotoPrint.width / 2,
              top: _ropeAt(x, box.maxWidth) - PhotoPrint.peg / 2,
              child: Pressable(
                onTap: onAdd,
                label: onAdd == null ? 'No photos' : 'Add photos',
                child: PhotoPrint.blank(
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          onAdd == null ? Icons.photo_outlined : Icons.add_photo_alternate_outlined,
                          color: c.ink,
                          size: 28,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          onAdd == null ? 'No photos' : 'Add photos',
                          style: Type.smallStrong.ink(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
