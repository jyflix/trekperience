import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/map/india_map.dart';
import '../../core/map/india_shapes.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../domain/domain.dart';

/// Where [IndiaMap] stands its pins in a box of [size], given the same
/// [padding] and [focus].
class MapView {
  const MapView(this.size, this.padding, this.focus);

  final Size size;
  final EdgeInsets padding;

  /// Null for the whole country.
  final MapFocus? focus;

  Offset placeOf(Trek trek) {
    final room = padding.deflateSize(size);
    final fit = math.max(
      .01,
      math.min(room.width / indiaFrameWidth, room.height / indiaFrameHeight),
    );
    final centre = switch (focus) {
      null => const Offset(indiaFrameWidth / 2, indiaFrameHeight / 2),
      (:final lat, :final lng, zoom: _) => IndiaGeometry.project(lat, lng),
    };
    return Offset(padding.left + room.width / 2, padding.top + room.height / 2) +
        (IndiaGeometry.project(trek.high.lat, trek.high.lng) - centre) * (fit * (focus?.zoom ?? 1));
  }
}

/// A road folding into a map and out again.
class Fold {
  const Fold({required this.at, required this.stage, required this.placeOf});

  /// 0 when every stone is on the road, 1 when they have all landed.
  final Animation<double> at;

  /// The box both the road and the map fill. Its key's widget must be an
  /// ancestor of every [Folding].
  final GlobalKey stage;

  /// Where a trek's pin stands in the [stage].
  final Offset Function(Trek trek) placeOf;
}

/// Carries a stone between its place beside the road and its pin on the map.
///
/// The stone finds out where it stands at the moment it is painted, so it can
/// start from anywhere the road happens to be scrolled to, and only the layer
/// it lives in moves: nothing is built or laid out on the way.
class Folding extends SingleChildRenderObjectWidget {
  const Folding({required this.fold, required this.trek, super.child, super.key});

  final Fold fold;
  final Trek trek;

  /// Width of a pin on the map.
  static const double pin = 16;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFolding(fold, trek);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFolding)
        ..fold = fold
        ..trek = trek;
}

class _RenderFolding extends RenderProxyBox {
  _RenderFolding(this._fold, this._trek);

  /// The top of the road leaves first and the rest follows, over this share of
  /// the whole movement.
  static const _spread = .45;

  Fold _fold;
  set fold(Fold value) {
    if (identical(value, _fold)) return;
    if (attached && value.at != _fold.at) {
      _fold.at.removeListener(markNeedsPaint);
      value.at.addListener(markNeedsPaint);
    }
    _fold = value;
    markNeedsPaint();
  }

  Trek _trek;
  set trek(Trek value) {
    if (identical(value, _trek)) return;
    _trek = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _fold.at.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _fold.at.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final t = _fold.at.value;
    final stage = _fold.stage.currentContext?.findRenderObject();
    if (t == 0 || child == null || stage is! RenderBox) return super.paint(context, offset);

    final home = localToGlobal(Offset.zero, ancestor: stage) & size;
    final late = clamp01(home.center.dy / stage.size.height);
    final own = clamp01(t * (1 + _spread) - late * _spread);
    final there = Motion.cross.transform(own);
    final alpha = 1 - clamp01((own - .88) / .12);
    if (alpha == 0) return;

    final from = home.bottomCenter, to = _fold.placeOf(_trek);
    final way = to - from;
    final bulge = math.sin(there * math.pi);
    final side = from.dx < stage.size.width / 2 ? -1.0 : 1.0;
    // A small arc, each side of the road swinging out its own way.
    final foot = from + way * there + Offset(-way.dy, way.dx) * (.10 * side * bulge);
    final scale = math.exp(lerp(0, math.log(Folding.pin / size.width), there));
    final local = foot - home.topLeft;
    final matrix = Matrix4.identity()
      ..translateByDouble(local.dx, local.dy, 0, 1)
      ..rotateZ(side * .09 * bulge)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-size.width / 2, -size.height, 0, 1);
    context.pushTransform(needsCompositing, offset, matrix, (context, offset) {
      if (alpha == 1) return super.paint(context, offset);
      context.pushOpacity(offset, (alpha * 255).round(), super.paint);
    });
  }
}
