import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';

/// Stones on both sides of a road, the right side a little further along. On a
/// tablet there are two on each side, and the road keeps to the middle.
///
/// The child at [signAt] is the signpost at the head of the road; all others
/// are stones, left and right in turn. Knowing where every stone stands without
/// building it is what lets the stones walk to a new place when the order
/// changes, and come back to the right one from the map.
@immutable
class Roadside {
  const Roadside({required this.width, required this.signHeight, this.letters = 1});

  final double width;
  final double signHeight;

  /// How large the phone's letters are.
  final double letters;

  static const double lane = 14, gap = 20;

  /// Two abreast for as long as no stone would get wider than this, and two
  /// stones more as soon as all of them are [_narrowest].
  static const double _widest = 240, _narrowest = 170;

  /// Child index of the signpost, right after the first stone.
  static const signAt = 1;

  int get abreast => width - Space.gutter * 2 >= _narrowest * 4 + lane * 3 ? 4 : 2;

  double get stoneWidth =>
      math.min(_widest, (width - Space.gutter * 2 - lane * (abreast - 1)) / abreast);

  /// What is left over beside the outer stones.
  double get side => (width - stoneWidth * abreast - lane * (abreast - 1)) / 2;

  /// Half as high again as it is wide, or as much as a narrow stone needs for a
  /// name on two lines and something of the view above it.
  double get stoneHeight => math.max(stoneWidth * 1.5, 80 + 130 * letters.clamp(1, 1.2));
  double get step => stoneHeight + gap;

  /// How much further along the right side starts.
  double get lag => signHeight + gap;

  double _left(int column) => side + column * (stoneWidth + lane);

  /// The column right of the road, which the signpost heads.
  int get _signed => abreast ~/ 2;

  /// The place of the [n]th stone, from the head of the road.
  Rect stone(int n) {
    final column = n % abreast;
    return Rect.fromLTWH(
      _left(column),
      (n ~/ abreast) * step + (column == _signed ? lag : 0),
      stoneWidth,
      stoneHeight,
    );
  }

  Rect get sign => Rect.fromLTWH(_left(_signed), 0, math.max(0, stoneWidth), signHeight);

  /// The first stone that may still be in view at [offset], and the last.
  int firstAt(double offset) =>
      math.max(0, ((offset - lag - stoneHeight) / step).floor()) * abreast;
  int lastAt(double offset) => (offset / step).floor() * abreast + abreast - 1;

  static int childOf(int stone) => stone < signAt ? stone : stone + 1;
  static int stoneAt(int child) => child < signAt ? child : child - 1;

  double length(int stones) => [
    signHeight,
    for (var n = math.max(0, stones - abreast); n < stones; n++) stone(n).bottom,
  ].reduce(math.max);

  @override
  bool operator ==(Object other) =>
      other is Roadside &&
      other.width == width &&
      other.signHeight == signHeight &&
      other.letters == letters;

  @override
  int get hashCode => Object.hash(width, signHeight, letters);
}

class RoadsideDelegate extends SliverGridDelegate {
  const RoadsideDelegate({required this.signHeight, required this.letters});

  final double signHeight, letters;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) => _RoadsideLayout(
    Roadside(width: constraints.crossAxisExtent, signHeight: signHeight, letters: letters),
  );

  @override
  bool shouldRelayout(RoadsideDelegate old) =>
      old.signHeight != signHeight || old.letters != letters;
}

class _RoadsideLayout extends SliverGridLayout {
  const _RoadsideLayout(this.road);

  final Roadside road;

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final place = index == Roadside.signAt ? road.sign : road.stone(Roadside.stoneAt(index));
    return SliverGridGeometry(
      scrollOffset: place.top,
      crossAxisOffset: place.left,
      mainAxisExtent: place.height,
      crossAxisExtent: place.width,
    );
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) =>
      Roadside.childOf(road.firstAt(scrollOffset));

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) =>
      Roadside.childOf(road.lastAt(scrollOffset));

  @override
  double computeMaxScrollOffset(int childCount) => road.length(childCount - 1);
}

/// The road itself, swinging into the room beside each arch. Goes on a
/// `DecoratedSliver` behind the stones.
class RoadDecoration extends Decoration {
  const RoadDecoration({
    required this.signHeight,
    required this.letters,
    required this.palette,
    required this.fade,
  });

  final double signHeight, letters;
  final Palette palette;

  /// 1 when the road is there, 0 when it has given way to the map.
  final Animation<double> fade;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _RoadPainter(this, onChanged);

  @override
  bool operator ==(Object other) =>
      other is RoadDecoration &&
      other.signHeight == signHeight &&
      other.letters == letters &&
      other.palette == palette &&
      other.fade == fade;

  @override
  int get hashCode => Object.hash(signHeight, letters, palette, fade);
}

class _RoadPainter extends BoxPainter {
  _RoadPainter(this.look, super.onChanged) {
    if (onChanged case final changed?) look.fade.addListener(changed);
  }

  final RoadDecoration look;
  Size? _size;
  Path _road = Path(), _dashes = Path();

  void _lay(Size size) {
    if (_size == size) return;
    _size = size;
    final road = Roadside(width: size.width, signHeight: look.signHeight, letters: look.letters);
    final middle = size.width / 2;
    final post = Signpost.footOf(road.sign);
    // Left beside a left arch, right beside a right one.
    double swing(double y) {
      final turn = (y - road.stoneWidth * .12) / road.step * 2 * math.pi;
      return middle - math.cos(turn) * 15 + math.sin(turn * 2.3) * 1.6;
    }

    // It sets off from the signpost and turns down between the stones.
    final joins = post.dy + road.stoneWidth * .42;
    _road = Path()
      ..moveTo(post.dx, post.dy)
      ..cubicTo(post.dx - 14, post.dy + 16, swing(joins) + 1, joins - 44, swing(joins), joins);
    for (var y = joins + 6; y <= size.height; y += 6) {
      _road.lineTo(swing(y), y);
    }
    _dashes = Path();
    for (final metric in _road.computeMetrics()) {
      for (var d = 4.0; d < metric.length; d += 17) {
        _dashes.addPath(metric.extractPath(d, math.min(d + 8, metric.length)), Offset.zero);
      }
    }
  }

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final alpha = look.fade.value;
    final size = configuration.size;
    if (alpha == 0 || size == null) return;
    _lay(size);
    final c = look.palette;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..drawPath(
        _road,
        pen
          ..strokeWidth = 11
          ..color = Color.lerp(c.sunken, c.line, .7)!.withValues(alpha: alpha),
      )
      ..drawPath(
        _dashes,
        pen
          ..strokeWidth = 1.7
          ..color = (c.night ? c.inkFaint : c.surface).withValues(alpha: alpha),
      )
      ..restore();
  }

  @override
  void dispose() {
    if (onChanged case final changed?) look.fade.removeListener(changed);
    super.dispose();
  }
}

/// A way off the road: where it leads and what happens there.
typedef SignArm = ({String label, IconData icon, VoidCallback onTap});

/// The signpost at the head of the road. Each arm is a button.
class Signpost extends StatelessWidget {
  const Signpost({required this.arms, super.key});

  final List<SignArm> arms;

  static double _arm(BuildContext context) => math.max(
    46,
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(13.5) * 1.3 + 22,
  );

  static const double _between = 6;

  /// Where the post stands in [place].
  static Offset footOf(Rect place) => Offset(place.left + place.width * .3, place.bottom - 2);

  /// Its height for [arms] arms, which the road needs before anything is laid
  /// out.
  static double heightFor(BuildContext context, int arms) =>
      _arm(context) * arms + _between * (arms - 1) + 14;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return CustomPaint(
      painter: _PostPainter(c),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Column(
          children: [
            const SizedBox(height: 4),
            for (final (i, arm) in arms.indexed)
              Padding(
                padding: EdgeInsets.only(
                  top: i == 0 ? 0 : _between,
                  // Arms on a real post are never cut to one length.
                  left: const [0.0, 9.0, 3.0][i % 3],
                  right: const [6.0, 0.0, 11.0][i % 3],
                ),
                child: Pressable(
                  onTap: arm.onTap,
                  depth: .04,
                  label: arm.label,
                  focusRadius: const BorderRadius.all(Radius.circular(8)),
                  child: Container(
                    height: _arm(context),
                    decoration: ShapeDecoration(
                      color: c.surface,
                      shape: _ArmBorder(BorderSide(color: c.line)),
                    ),
                    padding: const EdgeInsets.only(left: 12, right: 18),
                    child: LayoutBuilder(
                      builder: (context, box) => Row(
                        children: [
                          // The words matter more than the picture.
                          if (box.maxWidth > 112) ...[
                            Icon(arm.icon, size: 18, color: c.inkSoft),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: SnugText(
                              arm.label,
                              style: Type.smallStrong.ink(context).vary(width: 92),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A plank with one pointed end.
class _ArmBorder extends ShapeBorder {
  const _ArmBorder(this.side);

  final BorderSide side;

  Path _path(Rect r) {
    const tip = 13.0, corner = Radius.circular(7);
    return Path()
      ..moveTo(r.left + corner.x, r.top)
      ..lineTo(r.right - tip, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.right - tip, r.bottom)
      ..lineTo(r.left + corner.x, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - corner.y), radius: corner)
      ..lineTo(r.left, r.top + corner.y)
      ..arcToPoint(Offset(r.left + corner.x, r.top), radius: corner)
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());

  @override
  ShapeBorder scale(double t) => _ArmBorder(side.scale(t));
}

class _PostPainter extends CustomPainter {
  const _PostPainter(this.c);

  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset(dx: x) = Signpost.footOf(Offset.zero & size);
    canvas
      ..drawOval(
        Rect.fromCenter(center: Offset(x, size.height - 2), width: 30, height: 6),
        Paint()..color = const Color(0xFF071219).withValues(alpha: c.night ? .38 : .13),
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(x - 3.5, 0, x + 3.5, size.height - 2),
          topLeft: const Radius.circular(3.5),
          topRight: const Radius.circular(3.5),
        ),
        Paint()..color = c.inkFaint,
      );
  }

  @override
  bool shouldRepaint(_PostPainter old) => old.c != c;
}
