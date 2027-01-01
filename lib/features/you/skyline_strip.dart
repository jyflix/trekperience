import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import 'skyline.dart';
import 'skyline_painter.dart';

/// A whole skyline at a glance, squeezed into the width there is.
class SkylineStrip extends StatefulWidget {
  const SkylineStrip({required this.walks, this.height = 96, super.key});

  final List<Walk> walks;
  final double height;

  @override
  State<SkylineStrip> createState() => _SkylineStripState();
}

class _SkylineStripState extends State<SkylineStrip> {
  SkylineLand? _land;

  SkylineLand _landFor(double width) {
    if (_land case final land? when (land.skyline.width - width).abs() < 1) return land;
    final natural = Skyline.of(widget.walks).width;
    return _land = SkylineLand(
      Skyline.of(widget.walks, stretch: width / natural),
      height: widget.height,
    );
  }

  @override
  void didUpdateWidget(SkylineStrip old) {
    super.didUpdateWidget(old);
    _land = null;
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) => RepaintBoundary(
        child: CustomPaint(
          size: Size(box.maxWidth, widget.height),
          painter: _StripPainter(_landFor(box.maxWidth), context.palette.ink),
        ),
      ),
    ),
  );
}

class _StripPainter extends CustomPainter {
  const _StripPainter(this.land, this.ink);

  final SkylineLand land;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final view = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(view);
    land
      ..paint(canvas, view, SkylinePainter.light)
      ..paintTrails(canvas, view, size.width, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.land != land || old.ink != ink;
}
