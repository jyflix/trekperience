import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/theme/palette.dart';

/// Marks a notice as new: a small sun over a ridge. Once it has been read the
/// sun goes down behind it.
class NoticeSun extends StatefulWidget {
  const NoticeSun({required this.up, this.wait = Duration.zero, super.key});

  final bool up;

  /// Before it starts to set. Lets a whole list go down one after another.
  final Duration wait;

  static const double size = 44;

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

  // The ridge in a box of one by one.
  static const _ridge = [
    Offset(0, .74), Offset(.18, .62), Offset(.30, .69), Offset(.54, .47), //
    Offset(.68, .60), Offset(.78, .55), Offset(1, .72),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = down.value;
    final box = Offset.zero & size;
    canvas
      ..save()
      ..clipPath(Path()..addOval(box))
      ..drawRect(box, Paint()..color = Color.lerp(c.sunWash, c.sunken, t)!)
      ..drawCircle(
        Offset(size.width * lerp(.40, .46, t), size.height * lerp(.36, .84, t)),
        size.width * .20,
        Paint()..color = Color.lerp(c.sun, c.warn, t * .8)!,
      );
    final hill = Path()..moveTo(0, size.height);
    for (final point in _ridge) {
      hill.lineTo(point.dx * size.width, point.dy * size.height);
    }
    hill
      ..lineTo(size.width, size.height)
      ..close();
    canvas
      ..drawPath(hill, Paint()..color = Color.lerp(c.ink, c.inkFaint, t)!)
      ..restore();
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.down != down || old.c != c;
}
