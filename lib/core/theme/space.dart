import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Distances, corners and the shapes built from them.
abstract final class Space {
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 36, xxxl = 56;

  /// The side margin of every screen.
  static const double gutter = 20;
  static const page = EdgeInsets.symmetric(horizontal: gutter);

  /// As wide as anything gets that is read or filled in. On a tablet, lines
  /// that ran from edge to edge would lose the eye on the way back.
  static const double widest = 640;

  /// The side margin where [context] is: [gutter] on a phone, and on a tablet
  /// whatever centres a column of [widest].
  static double sideOf(BuildContext context) =>
      math.max(gutter, (MediaQuery.sizeOf(context).width - widest) / 2);

  /// [page], with room for tablets. Scenes, maps and rows that scroll sideways
  /// may still use the whole width.
  static EdgeInsets pageOf(BuildContext context) =>
      EdgeInsets.symmetric(horizontal: sideOf(context));
}

abstract final class Corners {
  static const double tag = 7, control = 14, card = 20, sheet = 28;

  static const BorderRadius tagAll = BorderRadius.all(Radius.circular(tag));
  static const BorderRadius controlAll = BorderRadius.all(Radius.circular(control));
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius sheetTop = BorderRadius.vertical(top: Radius.circular(sheet));
}

/// The outline of a milestone: a full arch on a straight-sided slab.
///
/// This is the app's one signature shape. Use it for a trek, a stamp or a
/// milestone, never as a generic card.
class StoneBorder extends ShapeBorder {
  const StoneBorder({this.foot = 14, this.rise, this.side = BorderSide.none});

  /// Corner radius at the base.
  final double foot;

  /// Height of the arch. Defaults to half the width, a true semicircle.
  final double? rise;
  final BorderSide side;

  Path _path(Rect r) {
    final arch = (rise ?? r.width / 2).clamp(0.0, r.height - foot);
    final f = foot.clamp(0.0, r.width / 2);
    return Path()
      ..moveTo(r.left, r.top + arch)
      ..arcToPoint(Offset(r.right, r.top + arch), radius: Radius.elliptical(r.width / 2, arch))
      ..lineTo(r.right, r.bottom - f)
      ..arcToPoint(Offset(r.right - f, r.bottom), radius: Radius.circular(f))
      ..lineTo(r.left + f, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - f), radius: Radius.circular(f))
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect.deflate(side.width));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) =>
      StoneBorder(foot: foot * t, rise: rise == null ? null : rise! * t, side: side.scale(t));
}
