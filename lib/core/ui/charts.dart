import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../motion/ascend.dart';
import '../motion/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';

/// Series colours, in the order they must be assigned. Checked for contrast
/// and colour-blind separation on both the day and night surfaces; do not
/// reorder them or add a fifth. Fold the rest into "Other".
abstract final class ChartTones {
  static const _day = [Color(0xFF2F73BD), Color(0xFFDB6A1E), Color(0xFF8A4FB8), Color(0xFF1E8A5A)];
  static const _night = [
    Color(0xFF4C93DD),
    Color(0xFFE07A36),
    Color(0xFFA673D6),
    Color(0xFF2FA36E),
  ];

  static List<Color> of(BuildContext context) => context.palette.night ? _night : _day;
}

typedef Bar = ({String label, double value, String? display});

/// Columns for one measure across a handful of categories or months.
/// Tap or drag across to read a value; the tallest is labelled at rest.
class ColumnChart extends StatefulWidget {
  const ColumnChart({
    required this.bars,
    this.height = 168,
    this.color,
    this.highlight,
    this.semanticsLabel,
    super.key,
  });

  final List<Bar> bars;
  final double height;
  final Color? color;

  /// Index drawn at full strength while the rest recede, e.g. this month.
  final int? highlight;
  final String? semanticsLabel;

  @override
  State<ColumnChart> createState() => _ColumnChartState();
}

class _ColumnChartState extends State<ColumnChart> {
  int? _at;

  void _pick(double x, double width) {
    final i = (x / width * widget.bars.length).floor().clamp(0, widget.bars.length - 1);
    if (i != _at) {
      Haptics.tick();
      setState(() => _at = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label:
          widget.semanticsLabel ??
          widget.bars.map((b) => '${b.label}: ${b.display ?? b.value.round()}').join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, box.maxWidth),
            onHorizontalDragEnd: (_) => setState(() => _at = null),
            child: Reveal(
              builder: (context, t) => CustomPaint(
                size: Size.infinite,
                painter: _ColumnPainter(
                  bars: widget.bars,
                  t: t,
                  at: _at,
                  highlight: widget.highlight,
                  color: widget.color ?? ChartTones.of(context).first,
                  c: c,
                  scaler: scaler,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColumnPainter extends CustomPainter {
  _ColumnPainter({
    required this.bars,
    required this.t,
    required this.at,
    required this.highlight,
    required this.color,
    required this.c,
    required this.scaler,
  });

  final List<Bar> bars;
  final double t;
  final int? at;
  final int? highlight;
  final Color color;
  final Palette c;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final max = math.max(1e-9, bars.map((b) => b.value).reduce(math.max));
    const foot = 22.0, head = 22.0;
    final plot = size.height - foot - head;
    final slot = size.width / bars.length;
    final w = math.min(24.0, slot * .62);
    final base = head + plot;
    canvas.drawLine(
      Offset(0, base + .5),
      Offset(size.width, base + .5),
      Paint()
        ..color = c.line
        ..strokeWidth = 1,
    );
    final top = bars.indexWhere((b) => b.value == max);
    final labelled = at ?? highlight ?? top;
    for (final (i, b) in bars.indexed) {
      // Columns rise one after another, left to right.
      final local = Curves.easeOutCubic.transform(
        ((t * 1.5) - i / bars.length * .5).clamp(0.0, 1.0),
      );
      final h = math.max<double>(b.value > 0 ? 3.0 : 0.0, b.value / max * plot) * local;
      final x = slot * (i + .5);
      final strong = at != null ? i == at : (highlight == null || i == highlight);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x - w / 2, base - h, w, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()..color = strong ? color : color.withValues(alpha: .38),
      );
      if (bars.length <= 8 || i.isEven || i == labelled) {
        _text(
          canvas,
          b.label,
          Offset(x, base + 6),
          Type.caption.copyWith(color: i == labelled ? c.ink : c.inkSoft),
          slot,
          size.width,
        );
      }
      if (i == labelled && t > .6 && b.value > 0) {
        _text(
          canvas,
          b.display ?? '${b.value.round()}',
          Offset(x, base - h - 18),
          Type.smallStrong.copyWith(color: c.ink.withValues(alpha: (t - .6) / .4)),
          double.infinity,
          size.width,
        );
      }
    }
  }

  void _text(
    Canvas canvas,
    String s,
    Offset topCenter,
    TextStyle style,
    double maxWidth,
    double limit,
  ) {
    final p = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler.clamp(maxScaleFactor: 1.2),
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    final x = (topCenter.dx - p.width / 2).clamp(0.0, math.max<double>(0, limit - p.width));
    p
      ..paint(canvas, Offset(x, topCenter.dy))
      ..dispose();
  }

  @override
  bool shouldRepaint(_ColumnPainter old) =>
      old.t != t || old.at != at || old.bars != bars || old.c != c || old.highlight != highlight;
}

/// Horizontal bars for ranked names. Each row is a real widget, so labels
/// wrap, scale and read out properly.
class RankedBars extends StatelessWidget {
  const RankedBars({required this.rows, this.color, this.onTap, super.key});

  final List<Bar> rows;
  final Color? color;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final max = rows.isEmpty ? 1.0 : math.max(1e-9, rows.map((r) => r.value).reduce(math.max));
    final tone = color ?? ChartTones.of(context).first;
    return Reveal(
      builder: (context, t) => Column(
        children: [
          for (final (i, r) in rows.indexed)
            Semantics(
              label: '${r.label}: ${r.display ?? r.value.round()}',
              button: onTap != null,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap == null ? null : () => onTap!(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.label,
                              style: Type.small.copyWith(color: c.ink),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            r.display ?? '${r.value.round()}',
                            style: Type.smallStrong.copyWith(color: c.ink),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 8,
                        child: FractionallySizedBox(
                          widthFactor:
                              (r.value /
                                      max *
                                      Curves.easeOutCubic.transform(
                                        ((t * 1.4) - i * .07).clamp(0.0, 1.0),
                                      ))
                                  .clamp(.004, 1.0),
                          alignment: Alignment.centerLeft,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: tone,
                              borderRadius: const BorderRadius.horizontal(
                                right: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One share of a whole, as a ring that draws itself.
class RingGauge extends StatelessWidget {
  const RingGauge({
    required this.value,
    required this.child,
    this.size = 92,
    this.stroke = 9,
    this.color,
    this.semanticsLabel,
    super.key,
  });

  /// 0-1.
  final double value;
  final Widget child;
  final double size;
  final double stroke;
  final Color? color;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      label: semanticsLabel ?? '${(value * 100).round()} percent',
      excludeSemantics: semanticsLabel != null,
      child: Reveal(
        builder: (context, reveal) => TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: Motion.settle,
          curve: Motion.cross,
          builder: (context, v, child) => CustomPaint(
            painter: _RingPainter(v * reveal, stroke, color ?? c.sun, c.sunken),
            child: child,
          ),
          child: SizedBox.square(
            dimension: size,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.color, this.track);

  final double v;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - stroke) / 2,
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, pen..color = track);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, pen..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color || old.track != track;
}

/// The shape of a series with no axes, for use beside a number.
class Sparkline extends StatelessWidget {
  const Sparkline({required this.values, this.color, this.height = 36, super.key});

  final List<double> values;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Reveal(
      builder: (context, t) => CustomPaint(
        size: Size(double.infinity, height),
        painter: _SparkPainter(
          values,
          t,
          color ?? ChartTones.of(context).first,
          context.palette.surface,
        ),
      ),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.t, this.color, this.ring);

  final List<double> values;
  final double t;
  final Color color;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final span = hi - lo == 0 ? 1.0 : hi - lo;
    const pad = 6.0;
    Offset at(int i) => Offset(
      pad + (size.width - pad * 2) * i / (values.length - 1),
      pad + (size.height - pad * 2) * (1 - (values[i] - lo) / span),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height))
      ..drawPath(area, Paint()..color = color.withValues(alpha: .10))
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = color,
      )
      ..restore();
    if (t > .95) {
      final end = at(values.length - 1);
      canvas
        ..drawCircle(end, 6, Paint()..color = ring)
        ..drawCircle(end, 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.t != t || old.values != values || old.color != color;
}
