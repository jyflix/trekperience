import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Gives all its children the height of the tallest, so that both sides of a
/// ticket match. Unlike [IntrinsicHeight] it puts up with a [LayoutBuilder].
///
/// They lie on top of each other, or next to each other when there is a [gap].
class SameHeight extends MultiChildRenderObjectWidget {
  const SameHeight({required super.children, this.gap, super.key});

  final double? gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSameHeight(gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSameHeight).gap = gap;
}

/// A picture on top that takes whatever height is left over, then what is
/// printed under it, then the stub.
class TicketFace extends MultiChildRenderObjectWidget {
  TicketFace({
    required this.pictureHeight,
    required Widget picture,
    required Widget print,
    required Widget stub,
    super.key,
  }) : super(children: [picture, print, stub]);

  /// The least height of the picture.
  final double pictureHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTicketFace(pictureHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTicketFace).pictureHeight = pictureHeight;
}

class _SlotData extends ContainerBoxParentData<RenderBox> {}

abstract class _RenderSlots extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SlotData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SlotData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlotData) child.parentData = _SlotData();
  }

  Iterable<RenderBox> get _all sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  void _place(RenderBox child, Offset at) => (child.parentData! as _SlotData).offset = at;

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _RenderSameHeight extends _RenderSlots {
  _RenderSameHeight(this._gap);

  double? _gap;
  set gap(double? value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final gap = _gap;
    final width = gap == null
        ? constraints.maxWidth
        : (constraints.maxWidth - gap * (childCount - 1)) / childCount;
    var height = constraints.minHeight;
    for (final child in _all) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      height = math.max(height, child.size.height);
    }
    for (final (i, child) in _all.indexed) {
      // At least that high, which comes to the same. Whoever is told exactly how
      // high to be keeps to it, and does not speak up when letters grow.
      child.layout(
        BoxConstraints(minWidth: width, maxWidth: width, minHeight: height),
        parentUsesSize: true,
      );
      _place(child, Offset(gap == null ? 0 : i * (width + gap), 0));
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }
}

class _RenderTicketFace extends _RenderSlots {
  _RenderTicketFace(this._pictureHeight);

  double _pictureHeight;
  set pictureHeight(double value) {
    if (value == _pictureHeight) return;
    _pictureHeight = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final wide = BoxConstraints.tightFor(width: constraints.maxWidth);
    final [picture, print, stub] = _all.toList();
    print.layout(wide, parentUsesSize: true);
    stub.layout(wide, parentUsesSize: true);
    final printed = print.size.height + stub.size.height;
    final height = math.max(constraints.minHeight, printed + _pictureHeight);
    final tall = height - printed;
    picture.layout(BoxConstraints.tight(Size(constraints.maxWidth, tall)), parentUsesSize: true);
    _place(picture, Offset.zero);
    _place(print, Offset(0, tall));
    _place(stub, Offset(0, height - stub.size.height));
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }
}
