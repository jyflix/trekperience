import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Text that is somewhere along the way: ahead of you, here, or behind.
///
/// Each line travels at its own pace, so a sentence arrives line by line from
/// the direction you are going and leaves the same way. Only painting follows
/// [away]; the layout stays put.
class TravellingText extends LeafRenderObjectWidget {
  const TravellingText(
    this.text, {
    required this.style,
    required this.away,
    this.from = 0,
    super.key,
  });

  final String text;
  final TextStyle style;

  /// How far off this text is: 1 is one stop ahead, 0 is here, -1 is one stop
  /// behind.
  final ValueListenable<double> away;

  /// The number of lines above this block, so that it follows them.
  final int from;

  @override
  RenderTravellingText createRenderObject(BuildContext context) => RenderTravellingText(
    text: text,
    style: DefaultTextStyle.of(context).style.merge(style),
    scaler: MediaQuery.textScalerOf(context),
    away: away,
    from: from,
  );

  @override
  void updateRenderObject(BuildContext context, RenderTravellingText renderObject) => renderObject
    ..say(text, DefaultTextStyle.of(context).style.merge(style), MediaQuery.textScalerOf(context))
    ..away = away
    ..from = from;
}

class RenderTravellingText extends RenderBox {
  RenderTravellingText({
    required String text,
    required TextStyle style,
    required TextScaler scaler,
    required this._away,
    required this.from,
  }) : _text = text,
       _painter = TextPainter(
         text: TextSpan(text: text, style: style),
         textDirection: TextDirection.ltr,
         textScaler: scaler,
       );

  final TextPainter _painter;
  String _text;
  int from;
  List<Rect> _lines = const [];

  ValueListenable<double> _away;
  set away(ValueListenable<double> value) {
    if (identical(value, _away)) return;
    if (attached) _away.removeListener(markNeedsPaint);
    _away = value;
    if (attached) _away.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  void say(String text, TextStyle style, TextScaler scaler) {
    final span = TextSpan(text: text, style: style);
    if (_painter.text == span && _painter.textScaler == scaler) return;
    _text = text;
    _painter
      ..text = span
      ..textScaler = scaler;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _away.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _away.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }

  /// Breaks the lines evenly, so that no word is left alone on the last one.
  void _wrap(double room) {
    _painter.layout(maxWidth: room);
    final lines = _painter.computeLineMetrics().length;
    if (lines < 2) return;
    var tight = math.max(room * .4, _painter.minIntrinsicWidth), loose = room;
    for (var i = 0; i < 7; i++) {
      final middle = (tight + loose) / 2;
      _painter.layout(maxWidth: middle);
      _painter.computeLineMetrics().length > lines ? tight = middle : loose = middle;
    }
    _painter.layout(maxWidth: loose);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    _wrap(constraints.maxWidth);
    return constraints.constrain(Size(constraints.maxWidth, _painter.height));
  }

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    var top = 0.0;
    _lines = [
      for (final line in _painter.computeLineMetrics())
        Rect.fromLTWH(0, top, size.width, () {
          top += line.height;
          return line.height;
        }()),
    ];
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final away = _away.value;
    if (away.abs() >= 1) return;
    final canvas = context.canvas;
    if (away == 0) {
      _painter.paint(canvas, offset);
      return;
    }
    for (final (i, line) in _lines.indexed) {
      final k = from + i;
      final seen = 1 - away.abs() * (1.7 + k * .16);
      if (seen <= 0) continue;
      // Letters reach over the edges of their line, so the clip is generous to
      // the sides and a little above and below.
      final strip = line.shift(offset).inflate(3);
      canvas
        ..save()
        ..translate(away * size.width * (.62 + k * .14), 0)
        ..clipRect(Rect.fromLTRB(strip.left - 20, strip.top, strip.right + 60, strip.bottom))
        ..saveLayer(
          strip.inflate(20),
          Paint()..color = Color.from(alpha: seen * seen, red: 0, green: 0, blue: 0),
        );
      _painter.paint(canvas, offset);
      canvas
        ..restore()
        ..restore();
    }
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _text
      ..textDirection = TextDirection.ltr;
  }
}
