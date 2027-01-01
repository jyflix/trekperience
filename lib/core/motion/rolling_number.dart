import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/type.dart';
import 'motion.dart';

/// A number that turns like an odometer.
///
/// Digits are grouped the Indian way (1,25,000). The style must use tabular
/// figures, as `Type.figure` does, so columns keep their width.
class RollingNumber extends ImplicitlyAnimatedWidget {
  const RollingNumber(
    this.value, {
    required this.style,
    this.prefix = '',
    this.suffix = '',
    this.suffixStyle,
    this.decimals = 0,
    this.from,
    this.semanticsLabel,
    super.duration = const Duration(milliseconds: 900),
    super.curve = Motion.ascend,
    super.key,
  });

  final num value;
  final TextStyle style;
  final String prefix;
  final String suffix;
  final TextStyle? suffixStyle;
  final int decimals;

  /// Where to count from the first time it appears. Null appears at rest.
  final num? from;
  final String? semanticsLabel;

  /// Groups 1234567 as 12,34,567.
  static String group(int n) {
    final s = n.abs().toString();
    if (s.length <= 3) return '${n < 0 ? '-' : ''}$s';
    var head = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (head.length > 2) {
      parts.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) parts.insert(0, head);
    return '${n < 0 ? '-' : ''}${parts.join(',')},${s.substring(s.length - 3)}';
  }

  @override
  ImplicitlyAnimatedWidgetState<RollingNumber> createState() => _RollingNumberState();
}

class _RollingNumberState extends AnimatedWidgetBaseState<RollingNumber> {
  Tween<double>? _tween;

  @override
  void initState() {
    super.initState();
    final from = widget.from;
    if (from != null && from != widget.value) {
      _tween = Tween(begin: from.toDouble(), end: widget.value.toDouble());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Motion.reduced(context) ? controller.value = 1 : controller.forward(from: 0);
      });
    }
  }

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _tween = visitor(
      _tween,
      widget.value.toDouble(),
      (v) => Tween<double>(begin: v as double),
    ) as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = DefaultTextStyle.of(context).style.merge(widget.style).asThePhoneHasIt(context);
    final cell = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final w = cell.width, h = cell.height;
    final baseline = cell.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    cell.dispose();

    final unit = math.pow(10, widget.decimals).toDouble();
    final shown = Motion.reduced(context)
        ? widget.value.toDouble()
        : (_tween?.evaluate(animation) ?? widget.value.toDouble());
    final scaled = shown.abs() * unit;
    final target = widget.value.abs() * unit;
    final places = math.max(
      widget.decimals + 1,
      math.max(scaled, target).floor().toString().length,
    );

    Widget digit(double d) {
      final low = d.floor() % 10, high = (low + 1) % 10;
      final t = d - d.floor();
      return SizedBox(
        width: w,
        height: h,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                top: -h * t,
                child: Text('$low', style: style),
              ),
              if (t > 0)
                Positioned(
                  top: h * (1 - t),
                  child: Text('$high', style: style),
                ),
            ],
          ),
        ),
      );
    }

    // The last place turns freely. Each place above waits for the one below
    // to go from 9 to 0, and turns with it.
    final digits = <double>[];
    var carry = scaled - scaled.floorToDouble();
    for (var p = 0; p < places; p++) {
      final whole = (scaled / math.pow(10, p)).floor() % 10;
      digits.add(whole + carry);
      carry = whole == 9 ? carry : 0;
    }

    final cells = <Widget>[];
    if (shown < 0) cells.add(Text('-', style: style));
    for (var p = places - 1; p >= 0; p--) {
      final live = p <= widget.decimals || scaled >= math.pow(10, p) * .999;
      if (!live) continue;
      cells.add(digit(digits[p]));
      final left = p - widget.decimals;
      if (p > 0 && left == 0) {
        cells.add(Text('.', style: style));
      } else if (left == 3 || (left > 3 && (left - 3).isEven)) {
        cells.add(Text(',', style: style));
      }
    }

    final fixed = widget.decimals == 0
        ? RollingNumber.group(widget.value.round())
        : widget.value.toStringAsFixed(widget.decimals);
    return Semantics(
      label: widget.semanticsLabel ?? '${widget.prefix}$fixed${widget.suffix}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          if (widget.prefix.isNotEmpty) Text(widget.prefix, style: style),
          _BottomBaseline(
            baseline,
            child: SizedBox(
              height: h,
              child: Row(mainAxisSize: MainAxisSize.min, children: cells),
            ),
          ),
          if (widget.suffix.isNotEmpty) Text(widget.suffix, style: widget.suffixStyle ?? style),
        ],
      ),
    );
  }
}

/// Clipped stacks have no baseline of their own, so this one borrows the text's.
class _BottomBaseline extends SingleChildRenderObjectWidget {
  const _BottomBaseline(this.baseline, {super.child});

  final double baseline;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBottomBaseline(baseline);

  @override
  void updateRenderObject(BuildContext context, _RenderBottomBaseline render) =>
      render.baseline = baseline;
}

class _RenderBottomBaseline extends RenderProxyBox {
  _RenderBottomBaseline(this._baseline);

  double _baseline;
  set baseline(double v) {
    if (v == _baseline) return;
    _baseline = v;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baseline;

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) =>
      _baseline;
}
