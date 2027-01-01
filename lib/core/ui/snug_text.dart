import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/type.dart';

/// Text that narrows before it is cut off. The type family is variable, so a
/// long name such as "Kashmir Great Lakes" closes up a little instead of ending
/// in dots.
///
/// On one line the whole text is made to fit. With more [lines], its longest
/// word is, so that words wrap but never split, and then all of it as far as
/// narrower letters can do that.
class SnugText extends StatefulWidget {
  const SnugText(this.text, {this.style, this.lines = 1, this.align = TextAlign.start, super.key});

  final String text;

  /// That of the texts around it when left out.
  final TextStyle? style;

  /// How many lines it may take. Null for as many as it needs.
  final int? lines;
  final TextAlign align;

  /// The same for a painter that writes [text] itself: [style], narrowed until
  /// its longest word is no wider than [room].
  static TextStyle styleFor(String text, TextStyle style, {required double room, int lines = 1}) =>
      _SnugTextState._fitted((text, style, lines, room, TextDirection.ltr, TextScaler.noScaling));

  @override
  State<SnugText> createState() => _SnugTextState();
}

/// Where a line may end: at a space, or at the unseen one of an address.
final _ends = RegExp('[ \n\u200b]+');

class _SnugTextState extends State<SnugText> {
  /// What was measured last, and what came of it. A header builds its words
  /// again on every frame of a scroll, and most of them have not changed.
  (String, TextStyle, int?, double, TextDirection, TextScaler)? _measured;
  TextStyle? _way;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style).asThePhoneHasIt(context);
    final direction = Directionality.of(context), scaler = MediaQuery.textScalerOf(context);
    TextStyle way(double room) {
      final now = (widget.text, style, widget.lines, room, direction, scaler);
      if (now != _measured) {
        _measured = now;
        _way = _fitted(now);
      }
      return _way!;
    }

    return _Foretold(
      write: (room) => TextPainter(
        text: TextSpan(text: widget.text, style: way(room)),
        textDirection: direction,
        textScaler: scaler,
        textAlign: widget.align,
        maxLines: widget.lines,
        ellipsis: widget.lines == null ? null : '\u2026',
      )..layout(maxWidth: room),
      child: LayoutBuilder(
        builder: (context, box) => Text(
          widget.text,
          maxLines: widget.lines,
          overflow: widget.lines == null ? null : TextOverflow.ellipsis,
          textAlign: widget.align,
          style: way(box.maxWidth),
        ),
      ),
    );
  }

  static TextStyle _fitted((String, TextStyle, int?, double, TextDirection, TextScaler) what) {
    final (text, style, lines, room, direction, scaler) = what;
    final size = style.fontSize ?? 16;
    // What is held together with a hard space does not wrap either.
    final mustFit = lines == 1 ? [text] : text.split(_ends);
    double widest(TextStyle way) {
      var most = 0.0;
      for (final part in mustFit) {
        final painter = TextPainter(
          text: TextSpan(text: part, style: way),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (painter.width > most) most = painter.width;
        painter.dispose();
      }
      return most;
    }

    bool takesMore(TextStyle way) {
      if (lines == null || lines == 1) return false;
      final painter = TextPainter(
        text: TextSpan(text: text, style: way),
        textDirection: direction,
        textScaler: scaler,
        maxLines: lines,
      )..layout(maxWidth: room);
      final more = painter.didExceedMaxLines;
      painter.dispose();
      return more;
    }

    for (final way in [
      style,
      for (final width in const [92.0, 84.0, 76.0]) style.vary(width: width),
    ]) {
      if (widest(way) <= room && !takesMore(way)) return way;
    }
    final smaller = style.vary(width: 75).copyWith(fontSize: size * .88);
    if (lines == 1) return smaller;
    // A word has nowhere to go but into the next line, in two halves. Rather
    // than that, it gets as small as it has to.
    final most = widest(smaller);
    return most <= room
        ? smaller
        : smaller.copyWith(fontSize: size * .88 * (room / most * .99).clamp(.5, 1));
  }
}

/// Says how big the text will be before it is there, which the [LayoutBuilder]
/// inside cannot. Two buttons are made equally tall that way.
class _Foretold extends SingleChildRenderObjectWidget {
  const _Foretold({required this.write, required LayoutBuilder super.child});

  /// The text as it is written into a given room.
  final TextPainter Function(double room) write;

  @override
  _RenderForetold createRenderObject(BuildContext context) => _RenderForetold(write);

  @override
  void updateRenderObject(BuildContext context, _RenderForetold box) => box.write = write;
}

class _RenderForetold extends RenderProxyBox {
  _RenderForetold(this.write);

  TextPainter Function(double room) write;

  T _ask<T>(double room, T Function(TextPainter) what) {
    final painter = write(room);
    final answer = what(painter);
    painter.dispose();
    return answer;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _ask(0, (p) => p.minIntrinsicWidth);

  @override
  double computeMaxIntrinsicWidth(double height) => _ask(double.infinity, (p) => p.width);

  @override
  double computeMinIntrinsicHeight(double width) => _ask(width, (p) => p.height);

  @override
  double computeMaxIntrinsicHeight(double width) => _ask(width, (p) => p.height);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_ask(constraints.maxWidth, (p) => p.size));

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      _ask(constraints.maxWidth, (p) => p.computeDistanceToActualBaseline(baseline));
}
