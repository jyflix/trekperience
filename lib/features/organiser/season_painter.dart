import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'season_rows.dart';

/// Words that have been laid out once, so that sliding through a year does not
/// lay the same ones out on every frame.
class WordStock {
  final _made = <(String, TextStyle, double), TextPainter>{};

  TextPainter lay(String text, TextStyle style, double scale) {
    if (_made.length > 400) clear();
    return _made.putIfAbsent(
      (text, style, scale),
      () => TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(scale),
        maxLines: 1,
      )..layout(),
    );
  }

  void clear() {
    for (final painter in _made.values) {
      painter.dispose();
    }
    _made.clear();
  }
}

/// The weeks slide past a milestone that stands still: whatever it holds is
/// the chosen week. Every trek has a line, washed yellow in its good months
/// and hatched in those nobody should go, and its batches lie on it as bars
/// that fill with seats sold.
class SeasonPainter extends CustomPainter {
  SeasonPainter({
    required this.layout,
    required this.offset,
    required this.filled,
    required this.focus,
    required this.chosen,
    required this.today,
    required this.palette,
    required this.words,
  }) : super(repaint: Listenable.merge([offset, filled, focus]));

  final BoardLayout layout;

  /// How far the board has slid, in logical pixels.
  final ValueGetterListenable offset;

  /// From 0 to 1 while the bars fill for the first time.
  final Animation<double> filled;

  /// 1 while only the [chosen] trek is in the light.
  final Animation<double> focus;
  final String? chosen;
  final DateTime today;
  final Palette palette;
  final WordStock words;

  static final _coat = Role.organiser.cap;

  @override
  void paint(Canvas canvas, Size size) {
    final at = offset.value;
    final rows = layout.placed(at);
    final bottom = rows.isEmpty ? layout.rowsTop : rows.last.top + rows.last.height;
    final gate = _gate(bottom);
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPath(gate, Paint()..color = palette.surface);

    // The line for today runs over the lanes and under the batches.
    for (final place in rows) {
      _inItsLight(canvas, size, place, () {
        for (var i = 0; i < place.row.lanes.length; i++) {
          _season(canvas, size, place.row.trek, layout.laneOf(place, i), at);
        }
      });
    }
    _today(canvas, size, bottom, at);
    for (final place in rows) {
      _inItsLight(canvas, size, place, () => _row(canvas, size, place, at));
    }
    _weeks(canvas, size, gate, at);
  }

  /// Faint while another trek is chosen, and while it rises out of the past.
  void _inItsLight(Canvas canvas, Size size, PlacedRow place, VoidCallback draw) {
    final lit = chosen == null || chosen == place.row.trek.id ? 1.0 : 1 - .66 * focus.value;
    final alpha = lit * smoothstep(.35, 1, place.presence);
    if (alpha >= 1) return draw();
    canvas.saveLayer(
      Rect.fromLTWH(0, place.top - 9, size.width, place.height + 9),
      Paint()..color = Colors.black.withValues(alpha: alpha),
    );
    draw();
    canvas.restore();
  }

  /// The milestone the chosen week stands in.
  Path _gate(double bottom) => StoneBorder(foot: 9).getOuterPath(
    Rect.fromLTRB(
      BoardLayout.gateLeft - 1,
      0,
      BoardLayout.gateLeft + BoardLayout.weekWidth + 1,
      bottom + 2,
    ),
  );

  void _row(Canvas canvas, Size size, PlacedRow place, double at) {
    final row = place.row;
    for (final (i, batches) in row.lanes.indexed) {
      final lane = layout.laneOf(place, i);
      for (final d in batches) {
        final bar = layout.barOf(d, lane, at);
        if (bar.right > -20 && bar.left < size.width + 20) _bar(canvas, d, bar);
      }
    }
    final name = words.lay(row.trek.name, Type.smallStrong.copyWith(color: palette.ink), _scale);
    name.paint(canvas, Offset(Space.gutter, place.top + (layout.nameHeight - name.height) / 2 - 1));
    final next = layout.beyond(row, at);
    if (next != null) _beyond(canvas, size, place.top, next);
  }

  double get _scale => layout.scale;

  /// The trek's year along its lane.
  void _season(Canvas canvas, Size size, Trek trek, Rect lane, double at) {
    final first = layout.span.origin.plusDays(((at - BoardLayout.gateLeft) / 10).floor());
    var month = DateTime(first.year, first.month);
    while (true) {
      final next = DateTime(month.year, month.month + 1);
      final left = layout.xOf(month, at), right = layout.xOf(next, at);
      if (left > size.width) return;
      final band = Rect.fromLTRB(left + .75, lane.top, right - .75, lane.bottom);
      final good = trek.bestMonths.contains(month.month);
      canvas.drawRect(band, Paint()..color = good ? palette.sunWash : palette.sunken);
      if (trek.avoidMonths.contains(month.month)) _hatch(canvas, band, size);
      month = next;
    }
  }

  void _hatch(Canvas canvas, Rect band, Size size) {
    final pen = Paint()
      ..color = palette.inkFaint.withValues(alpha: palette.night ? .28 : .34)
      ..strokeWidth = 1;
    canvas
      ..save()
      ..clipRect(band);
    // Counted from the band's own edge, so the lines travel with the month.
    final skipped = math.max(0, ((-band.left - band.height) / 7).floor());
    for (
      var x = band.left - band.height + skipped * 7;
      x < math.min(band.right, size.width);
      x += 7
    ) {
      canvas.drawLine(Offset(x, band.bottom), Offset(x + band.height, band.top), pen);
    }
    canvas.restore();
  }

  void _bar(Canvas canvas, Departure d, Rect bar) {
    final over = d.batch.isOver;
    final coat = over ? Color.lerp(_coat, palette.inkFaint, .66)! : _coat;
    final shape = RRect.fromRectAndRadius(bar, Radius.circular(math.min(7, bar.width / 2)));
    // Fills from the near end of the year to the far one.
    final own = clamp01(filled.value * 1.6 - bar.left / layout.width * .6);
    final full = Rect.fromLTWH(bar.left, bar.top, bar.width * d.share * own, bar.height);
    canvas
      ..drawRRect(shape, Paint()..color = palette.surface)
      ..save()
      ..clipRRect(shape)
      ..drawRect(full, Paint()..color = coat)
      ..restore()
      ..drawRRect(
        shape.deflate(.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = coat,
      );

    _figure(canvas, d, bar, full);
    if (d.needsLeader) _mark(canvas, Offset(bar.right - 3, bar.top + 1));
  }

  /// The seats sold, whole on the paint or whole beside it, whichever has the
  /// room. Where neither has, on a slip over both.
  void _figure(Canvas canvas, Departure d, Rect bar, Rect painted) {
    final text = '${d.sold}/${d.batch.capacity}';
    final dark = words.lay(text, Type.figure(13.5).copyWith(color: palette.ink), _scale);
    final need = dark.width + 8;
    if (need > bar.width) return;
    final edge = bar.left + bar.width * d.share;
    Offset centred(double left, double right) =>
        Offset((left + right - dark.width) / 2, bar.center.dy - dark.height / 2);
    if (edge - bar.left >= need) {
      final light = words.lay(text, Type.figure(13.5).copyWith(color: Colors.white), _scale);
      // Comes to light with the paint while the bar fills.
      canvas
        ..save()
        ..clipRect(painted);
      light.paint(canvas, centred(bar.left, edge));
      canvas.restore();
    } else if (bar.right - edge >= need) {
      dark.paint(canvas, centred(edge, bar.right));
    } else {
      final spot = centred(bar.left, bar.right);
      final slip = (spot & dark.size).inflate(3.5).intersect(bar.deflate(3));
      canvas.drawRRect(
        RRect.fromRectAndRadius(slip, const Radius.circular(5)),
        Paint()..color = palette.surface,
      );
      dark.paint(canvas, spot);
    }
  }

  /// Nobody leads this one yet.
  void _mark(Canvas canvas, Offset at) {
    final r = 8.0 * math.min(_scale, 1.2);
    canvas
      ..drawCircle(at, r + 1.5, Paint()..color = palette.surface)
      ..drawCircle(at, r, Paint()..color = palette.warn);
    final glyph = words.lay(
      '!',
      Type.figure(13, weight: 800, width: 100).copyWith(color: palette.surface),
      math.min(_scale, 1.2),
    );
    glyph.paint(canvas, at - Offset(glyph.width / 2, glyph.height / 2));
  }

  void _beyond(Canvas canvas, Size size, double top, Departure next) {
    final text = words.lay(
      Format.range(next.batch.start, next.batch.start),
      Type.smallStrong.copyWith(color: palette.inkSoft),
      _scale,
    );
    final y = top + layout.nameHeight / 2 - 1;
    final x = size.width - Space.gutter - 14;
    text.paint(canvas, Offset(x - text.width, y - text.height / 2));
    canvas.drawPath(
      Path()
        ..moveTo(x + 7, y - 4)
        ..lineTo(x + 11, y)
        ..lineTo(x + 7, y + 4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.inkSoft,
    );
  }

  void _today(Canvas canvas, Size size, double bottom, double at) {
    final x = layout.xOf(today, at) + BoardLayout.dayWidth / 2;
    if (x < -8 || x > size.width + 8) return;
    final top = layout.capHeight + 6;
    canvas
      ..drawLine(
        Offset(x, top),
        Offset(x, bottom - 4),
        Paint()
          ..color = palette.sunInk
          ..strokeWidth = 1.5,
      )
      ..drawCircle(Offset(x, top), 6, Paint()..color = palette.surface)
      ..drawCircle(Offset(x, top), 4.5, Paint()..color = palette.sun)
      ..drawCircle(
        Offset(x, top),
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = palette.sunInk,
      );
  }

  /// The days of each week, and once more in white inside the painted cap.
  void _weeks(Canvas canvas, Size size, Path gate, double at) {
    _weekNames(canvas, size, at, palette.inkSoft, 1);
    final cap = Rect.fromLTRB(
      BoardLayout.gateLeft - 2,
      0,
      BoardLayout.gateLeft + BoardLayout.weekWidth + 2,
      layout.capHeight,
    );
    canvas
      ..save()
      ..clipRect(cap)
      ..clipPath(gate)
      ..drawRect(cap, Paint()..color = _coat);
    _weekNames(canvas, size, at, Role.organiser.onCap, 1.16);
    canvas.restore();
  }

  void _weekNames(Canvas canvas, Size size, double at, Color color, double grow) {
    final first = math.max(0, ((at - BoardLayout.gateLeft) / BoardLayout.weekWidth).floor());
    for (var week = first; week < layout.span.weeks; week++) {
      final start = layout.span.weekStart(week), end = start.plusDays(6);
      final x = layout.xOf(start, at) + BoardLayout.weekWidth / 2;
      if (x - BoardLayout.weekWidth > size.width) return;
      final days = words.lay(
        '${start.day}–${end.day}',
        Type.figure(16 * grow).copyWith(color: color),
        _scale,
      );
      final month = words.lay(
        start.month == end.month
            ? Format.monthShort(start.month)
            : '${Format.monthShort(start.month)}–${Format.monthShort(end.month)}',
        Type.caption.copyWith(color: color),
        _scale,
      );
      final base = lerp(layout.capHeight, 0, .1);
      month.paint(canvas, Offset(x - month.width / 2, base - month.height));
      days.paint(canvas, Offset(x - days.width / 2, base - month.height - days.height - 1));
    }
  }

  @override
  bool shouldRepaint(SeasonPainter old) =>
      old.layout != layout ||
      old.chosen != chosen ||
      old.palette != palette ||
      old.today != today ||
      old.offset != offset;
}

/// Somewhere to read a number from, and to hear that it has changed.
abstract interface class ValueGetterListenable implements Listenable {
  double get value;
}
