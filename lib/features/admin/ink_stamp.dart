import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';

/// The verdict as a rubber stamp leaves it: two frames, the word in both
/// scripts, the date and the name, and ink that did not take everywhere.
class InkStamp extends StatelessWidget {
  const InkStamp({required this.approved, required this.foot, super.key});

  final bool approved;

  /// The small line: when, and by whom.
  final String foot;

  static const size = Size(262, 128);

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      image: true,
      liveRegion: true,
      label: '${_word(approved)}, $foot',
      child: RepaintBoundary(
        child: CustomPaint(
          size: size,
          painter: _InkPainter(approved: approved, foot: foot, color: approved ? c.good : c.danger),
        ),
      ),
    );
  }
}

/// The stamp itself, seen from above: a block of wood with its print on top.
///
/// Like a milestone it keeps its colours in the dark. [height] is how far it is
/// off the paper, from 1 to 0.
class StampBlock extends StatelessWidget {
  const StampBlock({required this.approved, required this.height, super.key});

  final bool approved;
  final double height;

  static final size = Size(InkStamp.size.width + 26, InkStamp.size.height + 26);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size,
    painter: _BlockPainter(approved: approved, height: height, night: context.palette.night),
  );
}

String _word(bool approved) => approved ? 'Approved' : 'Not approved';

/// The print, shared by the block and the paper.
void _print(Canvas canvas, Size size, Color color, {required bool approved, String foot = ''}) {
  final whole = Offset.zero & size;
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..color = color;
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(whole.deflate(3), const Radius.circular(13)),
      pen..strokeWidth = 5,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(whole.deflate(10), const Radius.circular(7)),
      pen..strokeWidth = 1.5,
    );
  // Without a date there is more room for the word.
  final drop = foot.isEmpty ? 11.0 : 0.0;
  _line(
    canvas,
    size,
    approved ? 'स्वीकृत' : 'अस्वीकृत',
    Type.hindi(23, weight: 700).tint(color),
    15 + drop,
  );
  _line(
    canvas,
    size,
    _word(approved),
    Type.display.vary(weight: 800, width: approved ? 112 : 84).copyWith(fontSize: 38, color: color),
    45 + drop,
  );
  if (foot.isNotEmpty) {
    _line(canvas, size, foot, Type.caption.vary(width: 90).tint(color), size.height - 30);
  }
}

void _line(Canvas canvas, Size size, String text, TextStyle style, double top) {
  TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
      textAlign: TextAlign.center,
    )
    ..layout(minWidth: size.width - 32, maxWidth: size.width - 32)
    ..paint(canvas, Offset(16, top))
    ..dispose();
}

class _InkPainter extends CustomPainter {
  const _InkPainter({required this.approved, required this.foot, required this.color});

  final bool approved;
  final String foot;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer((Offset.zero & size).inflate(6), Paint()..color = const Color(0xE6000000));
    _print(canvas, size, color, approved: approved, foot: foot);
    _wear(canvas, size);
    canvas.restore();
  }

  /// Dry spots: specks all over and a few larger places where the rubber did
  /// not press.
  void _wear(Canvas canvas, Size size) {
    final r = math.Random(41);
    Offset spot() => Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
    final dry = Paint()..blendMode = BlendMode.dstOut;
    for (var i = 0; i < 5; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: spot(),
          width: 50 + 60 * r.nextDouble(),
          height: 18 + 22 * r.nextDouble(),
        ),
        dry..color = Colors.black.withValues(alpha: .12 + .14 * r.nextDouble()),
      );
    }
    for (var i = 0; i < 190; i++) {
      final s = .5 + 1.5 * r.nextDouble() * r.nextDouble();
      canvas.drawOval(
        Rect.fromCenter(center: spot(), width: s * 2.2, height: s * 1.4),
        dry..color = Colors.black.withValues(alpha: .5 + .5 * r.nextDouble()),
      );
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) =>
      old.color != color || old.approved != approved || old.foot != foot;
}

class _BlockPainter extends CustomPainter {
  const _BlockPainter({required this.approved, required this.height, required this.night});

  final bool approved;
  final double height;
  final bool night;

  static const _side = Color(0xFF8C6235);
  static const _top = Color(0xFFDDB680);
  static const _grain = Color(0xFFB98A52);

  @override
  void paint(Canvas canvas, Size size) {
    const corner = Radius.circular(15);
    final h = clamp01(height);
    final face = Offset.zero & size;
    // The shadow falls away to the lower right as the block is lifted.
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(face.shift(Offset(lerp(2, 20, h), lerp(8, 42, h))), corner),
        Paint()..color = const Color(0xFF071219).withValues(alpha: night ? .5 : lerp(.22, .12, h)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(face.shift(const Offset(0, 9)), corner),
        Paint()..color = _side,
      )
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(face, corner))
      ..drawRect(face, Paint()..color = _top);

    final r = math.Random(7);
    final vein = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 13; i++) {
      final y = size.height * (i + r.nextDouble()) / 13;
      final sway = 5 + 9 * r.nextDouble();
      canvas.drawPath(
        Path()
          ..moveTo(-4, y)
          ..cubicTo(size.width * .3, y - sway, size.width * .62, y + sway, size.width + 4, y - 3),
        vein
          ..strokeWidth = .8 + 1.5 * r.nextDouble()
          ..color = _grain.withValues(alpha: .3 + .3 * r.nextDouble()),
      );
    }
    canvas
      ..restore()
      ..save()
      ..translate(13, 13);
    _print(
      canvas,
      InkStamp.size,
      approved ? const Color(0xFF114A2A) : const Color(0xFF7D1024),
      approved: approved,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.approved != approved || old.height != height || old.night != night;
}
