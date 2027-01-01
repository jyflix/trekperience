import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';

/// Marks a notice as new: a small sun. Once it has been read the sun goes
/// down.
class NoticeSun extends StatefulWidget {
  const NoticeSun({required this.up, this.wait = Duration.zero, super.key});

  final bool up;

  /// Before it starts to set. Lets a whole list go down one after another.
  final Duration wait;

  static const double disc = 12;
  static const double size = disc + 5;

  @override
  State<NoticeSun> createState() => _NoticeSunState();
}

class _NoticeSunState extends State<NoticeSun> with SingleTickerProviderStateMixin {
  static const _setting = Duration(milliseconds: 760);

  late final _down = AnimationController(vsync: this, value: widget.up ? 0 : 1);
  late Animation<double> _way = _down;

  @override
  void didUpdateWidget(NoticeSun old) {
    super.didUpdateWidget(old);
    if (old.up == widget.up) return;
    if (widget.up || Motion.reduced(context)) {
      _way = _down;
      _down.value = widget.up ? 0 : 1;
      return;
    }
    final whole = widget.wait + _setting;
    _way = _down.drive(
      CurveTween(
        curve: Interval(
          widget.wait.inMilliseconds / whole.inMilliseconds,
          1,
          curve: Curves.easeInOut,
        ),
      ),
    );
    _down
      ..duration = whole
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(NoticeSun.size),
    painter: _SunPainter(_way, context.palette),
  );
}

class _SunPainter extends CustomPainter {
  _SunPainter(this.down, this.c) : super(repaint: down);

  final Animation<double> down;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final t = down.value;
    if (t == 1) return;
    final middle = size.center(Offset.zero);
    const sun = NoticeSun.disc / 2;
    canvas
      // A gap of the page around it, which closes once the sun has gone.
      ..drawCircle(middle, size.width / 2 * (1 - clamp01(t * 4 - 3)), Paint()..color = c.ground)
      ..save()
      // The horizon it goes down behind.
      ..clipRect(Rect.fromLTRB(0, 0, size.width, middle.dy + sun))
      ..drawCircle(
        middle.translate(0, NoticeSun.disc * t),
        sun,
        Paint()..color = Color.lerp(c.sun, c.warn, t * .8)!,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.down != down || old.c != c;
}
