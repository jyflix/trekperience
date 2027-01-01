import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';
import '../../data/store/bookings.dart';

/// What has become of a ticket.
enum TicketState {
  /// Still to be used.
  whole,

  /// Torn off at the meeting point.
  used,

  /// Not worth anything any more.
  cancelled,
}

/// A trip as a small ticket lying on its side: picture, perforation, facts.
/// Once it is used the stub is gone, and when it was cancelled so is the colour.
class SmallTicket extends StatelessWidget {
  const SmallTicket({
    required this.trip,
    required this.state,
    required this.when,
    required this.news,
    required this.onTap,
    this.links = const [],
    super.key,
  });

  final Trip trip;
  final TicketState state;

  /// The dates.
  final String when;

  /// What matters about it now.
  final String news;
  final VoidCallback onTap;
  final List<TicketLink> links;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return LayoutBuilder(
      builder: (context, box) {
        final cut = box.maxWidth < 320 ? 74.0 : 104.0;
        final clipper = _SideClipper(cut: cut, torn: state == TicketState.used);
        return CustomPaint(
          foregroundPainter: _EdgePainter(clipper, edge: c.line, hole: c.ground),
          child: ClipPath(
            clipper: clipper,
            child: Material(
              color: c.surface,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: cut,
                    child: _Picture(trip, faded: state == TicketState.cancelled),
                  ),
                  Padding(
                    padding: EdgeInsets.only(left: cut),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Pressable(
                          onTap: onTap,
                          depth: .015,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 96),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(18, 14, 18, links.isEmpty ? 14 : 4),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SnugText(
                                    trip.trek.name,
                                    style: Type.heading.copyWith(
                                      color: state == TicketState.cancelled ? c.inkSoft : c.ink,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(when, style: Type.small.soft(context)),
                                  const SizedBox(height: 6),
                                  Text(news, style: Type.smallStrong.ink(context)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (links.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 8, bottom: 4),
                            child: Wrap(children: links),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Something to do with a ticket, under its facts.
class TicketLink extends StatelessWidget {
  const TicketLink({required this.icon, required this.label, required this.onTap, super.key});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: context.palette.ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: Type.smallStrong
                    .ink(context)
                    .copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: context.palette.sun,
                      decorationThickness: 2,
                    ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Picture extends StatelessWidget {
  const _Picture(this.trip, {required this.faded});

  final Trip trip;
  final bool faded;

  /// Keeps only the lightness of a colour.
  static const _grey = ColorFilter.matrix([
    .3, .59, .11, 0, 0, //
    .3, .59, .11, 0, 0, //
    .3, .59, .11, 0, 0, //
    0, 0, 0, .55, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final scene = RepaintBoundary(child: Diorama(scene: trip.trek.scene, alive: false));
    return ExcludeSemantics(
      child: faded ? ColorFiltered(colorFilter: _grey, child: scene) : scene,
    );
  }
}

/// A ticket on its side. The stub on the right leaves half holes behind when it
/// is torn off.
class _SideClipper extends CustomClipper<Path> {
  const _SideClipper({required this.cut, required this.torn});

  final double cut;
  final bool torn;

  static const _corner = Radius.circular(18), _bite = 8.0, _hole = 3.2, _pitch = 10.0;

  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(18, 0)
      ..lineTo(cut - _bite, 0)
      ..arcToPoint(Offset(cut + _bite, 0), radius: const Radius.circular(_bite), clockwise: false);
    if (torn) {
      final count = (h / _pitch).floor();
      final pitch = h / count;
      path.lineTo(w, 0);
      for (var i = 0; i < count; i++) {
        final y = (i + .5) * pitch;
        path
          ..lineTo(w, y - _hole)
          ..arcToPoint(
            Offset(w, y + _hole),
            radius: const Radius.circular(_hole),
            clockwise: false,
          );
      }
      path.lineTo(w, h);
    } else {
      path
        ..lineTo(w - 18, 0)
        ..arcToPoint(Offset(w, 18), radius: _corner)
        ..lineTo(w, h - 18)
        ..arcToPoint(Offset(w - 18, h), radius: _corner);
    }
    return path
      ..lineTo(cut + _bite, h)
      ..arcToPoint(Offset(cut - _bite, h), radius: const Radius.circular(_bite), clockwise: false)
      ..lineTo(18, h)
      ..arcToPoint(Offset(0, h - 18), radius: _corner)
      ..lineTo(0, 18)
      ..arcToPoint(const Offset(18, 0), radius: _corner)
      ..close();
  }

  @override
  bool shouldReclip(_SideClipper old) => old.cut != cut || old.torn != torn;
}

class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.shape, {required this.edge, required this.hole});

  final _SideClipper shape;
  final Color edge;
  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      shape.getClip(size),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke,
    );
    final pen = Paint()
      ..color = hole
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var y = 15.0; y < size.height - 12; y += 9) {
      canvas.drawLine(Offset(shape.cut, y), Offset(shape.cut, y + .01), pen);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.shape.cut != shape.cut ||
      old.shape.torn != shape.torn ||
      old.edge != edge ||
      old.hole != hole;
}
