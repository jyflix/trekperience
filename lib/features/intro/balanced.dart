import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Breaks the lines of a short text evenly, so that no word is left alone on
/// the last one. It takes no more lines than the text needs anyway.
class Balanced extends SingleChildRenderObjectWidget {
  const Balanced({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBalanced();
}

class _RenderBalanced extends RenderProxyBox {
  BoxConstraints _narrowed(BoxConstraints constraints) {
    final text = child!;
    final room = constraints.maxWidth;
    if (!room.isFinite) return constraints;
    double tall(double width) => text.getDryLayout(BoxConstraints(maxWidth: width)).height;
    final needed = tall(room);
    var loose = room;
    var tight = math.min(room, math.max(room * .4, text.getMinIntrinsicWidth(double.infinity)));
    for (var i = 0; i < 7; i++) {
      final middle = (tight + loose) / 2;
      tall(middle) > needed ? tight = middle : loose = middle;
    }
    return BoxConstraints(maxWidth: loose.ceilToDouble().clamp(0, room));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_narrowed(constraints)));

  @override
  void performLayout() {
    child!.layout(_narrowed(constraints), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }
}
