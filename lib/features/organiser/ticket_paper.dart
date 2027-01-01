import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';

/// Two pieces of card held together by a line of holes: the ticket, and the
/// stub with the seats on it. A cancelled booking has its stub torn off.
class TicketPaper extends CustomPainter {
  const TicketPaper({
    required this.c,
    required this.torn,
    required this.open,
    required this.stubColor,
    required this.seed,
  });

  /// Width of the stub.
  static const stub = 84.0;
  static const _round = 16.0;
  static const notch = 7.0;

  final Palette c;

  /// How far the stub has come away, 0 to 1.
  final double torn;

  /// How far the lower leaf is folded down. The foot then has notches instead
  /// of round corners, where the two leaves meet.
  final double open;
  final Color stubColor;
  final int seed;

  /// Where the stub goes while it is torn off, for the words on it too.
  static Matrix4 drift(double torn, Size stubSize) {
    final middle = stubSize.center(Offset.zero);
    return Matrix4.translationValues(middle.dx + 6 * torn, middle.dy + 3 * torn, 0)
      ..rotateZ(.055 * torn)
      ..translateByDouble(-middle.dx, -middle.dy, 0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width - stub, h = size.height;
    final edge = _edge(h);

    final body = Path()
      ..moveTo(0, _round)
      ..arcToPoint(const Offset(_round, 0), radius: const Radius.circular(_round))
      ..lineTo(x - notch, 0)
      ..arcToPoint(Offset(x, notch), radius: const Radius.circular(notch), clockwise: false);
    for (final p in edge) {
      body.lineTo(x + p.dx * torn, p.dy);
    }
    body
      ..lineTo(x, h - notch)
      ..arcToPoint(Offset(x - notch, h), radius: const Radius.circular(notch), clockwise: false);
    _corner(body, Offset(0, h), left: true);
    body.close();

    final rest = Path()
      ..moveTo(0, notch)
      ..arcToPoint(const Offset(notch, 0), radius: const Radius.circular(notch), clockwise: false)
      ..lineTo(stub - _round, 0)
      ..arcToPoint(const Offset(stub, _round), radius: const Radius.circular(_round));
    _corner(rest, Offset(stub, h), left: false);
    rest
      ..lineTo(notch, h)
      ..arcToPoint(Offset(0, h - notch), radius: const Radius.circular(notch), clockwise: false);
    for (final p in edge.reversed) {
      rest.lineTo(p.dx * torn, p.dy);
    }
    rest.close();

    canvas
      ..drawPath(body, Paint()..color = c.surface)
      ..save()
      ..translate(x, 0)
      ..transform(drift(torn, Size(stub, h)).storage)
      ..drawPath(rest, Paint()..color = stubColor)
      ..restore();

    if (torn < 1) {
      final hole = Paint()..color = c.ground.withValues(alpha: 1 - torn);
      for (var y = notch + 5; y < h - notch - 2; y += 7) {
        canvas.drawCircle(Offset(x, y), 1.5, hole);
      }
    }
  }

  /// The lower corner: round on a closed ticket, a half hole on an open one.
  /// In between it is square for a moment.
  void _corner(Path path, Offset at, {required bool left}) {
    final bite = open > .5;
    final reach = bite ? notch * (open * 2 - 1) : _round * (1 - open * 2);
    final onFoot = at.translate(left ? reach : -reach, 0);
    final onSide = at.translate(0, -reach);
    final (from, to) = left ? (onFoot, onSide) : (onSide, onFoot);
    path
      ..lineTo(from.dx, from.dy)
      ..arcToPoint(to, radius: Radius.circular(reach), clockwise: !bite);
  }

  /// Torn paper never follows its holes exactly.
  List<Offset> _edge(double h) {
    final hand = math.Random(seed);
    return [
      for (var y = notch + 5; y < h - notch - 2; y += 7)
        Offset((hand.nextDouble() - .5) * 5, y + (hand.nextDouble() - .5) * 2),
    ];
  }

  @override
  bool shouldRepaint(TicketPaper old) =>
      old.torn != torn || old.open != open || old.c != c || old.stubColor != stubColor;
}

/// The lower half of a ticket. It hangs on its upper edge and folds down.
class FoldedLeaf extends StatelessWidget {
  const FoldedLeaf({required this.open, required this.child, super.key});

  /// 0 is folded away behind the ticket, 1 lies flat.
  final double open;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final angle = (1 - open) * math.pi / 2;
    return ClipRect(
      // Flat, the leaf needs no clip and its own shape does.
      clipper: open == 1 ? const _Loose() : null,
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: math.cos(angle),
        child: Transform(
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0011)
            ..rotateX(-angle),
          child: CustomPaint(
            painter: _LeafPainter(c, shade: 1 - open),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _Loose extends CustomClipper<Rect> {
  const _Loose();

  @override
  Rect getClip(Size size) => (Offset.zero & size).inflate(12);

  @override
  bool shouldReclip(_Loose old) => false;
}

class _LeafPainter extends CustomPainter {
  _LeafPainter(this.c, {required this.shade});

  final Palette c;
  final double shade;

  @override
  void paint(Canvas canvas, Size size) {
    const n = TicketPaper.notch;
    const bite = Radius.circular(n), round = Radius.circular(16);
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, n)
      ..arcToPoint(const Offset(n, 0), radius: bite, clockwise: false)
      ..lineTo(w - n, 0)
      ..arcToPoint(Offset(w, n), radius: bite, clockwise: false)
      ..lineTo(w, h - 16)
      ..arcToPoint(Offset(w - 16, h), radius: round)
      ..lineTo(16, h)
      ..arcToPoint(Offset(0, h - 16), radius: round)
      ..close();
    // Paper that leans away from the light is darker.
    canvas.drawPath(path, Paint()..color = Color.lerp(c.surface, Colors.black, shade * .28)!);
    final hole = Paint()..color = c.ground;
    for (var x = n + 6; x < w - n - 3; x += 7) {
      canvas.drawCircle(Offset(x, 0), 1.5, hole);
    }
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.shade != shade || old.c != c;
}
