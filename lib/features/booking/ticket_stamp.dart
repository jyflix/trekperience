import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// A rubber stamp in the shape of a milestone, with the uneven ink of one that
/// has been used all season.
///
/// Animate [t] from 0 to 1: it comes down from above the paper, strikes at
/// [strikeAt] and leaves its mark.
class TicketStamp extends StatelessWidget {
  const TicketStamp({
    required this.title,
    required this.detail,
    required this.ink,
    this.t = 1,
    this.width = 104,
    this.icon = Icons.check_rounded,
    super.key,
  });

  final String title;
  final String detail;
  final Color ink;
  final double t;
  final double width;
  final IconData icon;

  /// When it touches the paper.
  static const strikeAt = .30;

  static const _lean = -.19;
  static double heightFor(double width) => width * 1.16;

  @override
  Widget build(BuildContext context) {
    final fall = clamp01(t / strikeAt);
    final down = fall * fall;
    return Opacity(
      opacity: t <= 0 ? 0 : lerp(.2, 1, down),
      child: Transform.translate(
        offset: Offset(0, lerp(-52, 0, down)),
        child: Transform.rotate(
          angle: lerp(_lean - .24, _lean, down),
          child: Transform.scale(
            scale: lerp(1.9, 1, down),
            child: Semantics(
              label: '$title, $detail',
              excludeSemantics: true,
              child: RepaintBoundary(child: _WornInk(child: _mark())),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mark() => SizedBox(
    width: width,
    height: heightFor(width),
    child: DecoratedBox(
      decoration: ShapeDecoration(
        shape: StoneBorder(
          foot: width * .11,
          side: BorderSide(color: ink, width: width * .034),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(width * .068),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: StoneBorder(
              foot: width * .06,
              side: BorderSide(color: ink, width: 1.1),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(7, width * .13, 7, 7),
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: ink, size: 27),
                  Text(
                    title,
                    textScaler: TextScaler.noScaling,
                    style: Type.heading
                        .vary(weight: 760, width: 96)
                        .copyWith(color: ink, height: 1.15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    textScaler: TextScaler.noScaling,
                    style: Type.caption.copyWith(color: ink, height: 1.15),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Takes specks of ink away again, the way a stamp pad never covers evenly.
class _WornInk extends SingleChildRenderObjectWidget {
  const _WornInk({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWornInk();
}

class _RenderWornInk extends RenderProxyBox {
  Path? _specks;
  Size? _for;

  Path _specksFor(Size size) {
    if (_for == size) return _specks!;
    _for = size;
    final n = Noise(41);
    final path = Path();
    for (var i = 0; i < 190; i++) {
      final at = Offset(n.next() * size.width, n.next() * size.height);
      // Worn towards one foot, where the hand pressed less. Only a little where
      // the words are: one large speck makes another letter of a small t.
      final x = at.dx / size.width, y = at.dy / size.height;
      final bare = (x - .5).abs() < .36 && (y - .6).abs() < .2 ? .3 : 1.35 * (1 - x * .5 + y * .5);
      path.addOval(Rect.fromCircle(center: at, radius: .25 + n.next() * n.next() * bare));
    }
    return _specks = path;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas..saveLayer(offset & size, Paint());
    super.paint(context, offset);
    canvas
      ..translate(offset.dx, offset.dy)
      ..drawPath(_specksFor(size), Paint()..blendMode = BlendMode.dstOut)
      ..restore();
  }
}
