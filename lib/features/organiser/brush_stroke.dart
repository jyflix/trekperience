import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// One pass of a flat brush from left to right. The bristles never start or
/// stop together, which is what makes it paint and not a pill.
///
/// [to] is how far the brush has got, from 0 to 1. An [openStart] or [openEnd]
/// runs off the edge, for a stroke that carries on elsewhere.
void paintBrushStroke(
  Canvas canvas,
  Rect rect, {
  required Color color,
  required int seed,
  double to = 1,
  bool openStart = false,
  bool openEnd = false,
}) {
  if (to <= 0) return;
  const bristles = 7;
  final hand = math.Random(seed * 71 + 13);
  final tall = rect.height / bristles;
  final wet = Paint();
  for (var i = 0; i < bristles; i++) {
    // Worn towards the edges of the brush.
    final edge = ((i - (bristles - 1) / 2).abs() / ((bristles - 1) / 2));
    final ragged = 2 + edge * 5;
    final left = openStart ? rect.left - 2 : rect.left + hand.nextDouble() * ragged;
    final right = openEnd ? rect.right + 2 : rect.right - hand.nextDouble() * ragged;
    final tone = hand.nextDouble() * .09;
    final reach = (right - left) * to;
    if (reach < 1) continue;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, rect.top + i * tall - .35, reach, tall + .7),
        Radius.circular(tall * .5),
      ),
      wet..color = Color.lerp(color, Colors.black, tone)!,
    );
  }
}
