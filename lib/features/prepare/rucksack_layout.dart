import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'gear_look.dart';

/// The rucksack's own measure. The ground is y = 0, up is negative, and x = 0
/// runs down the middle of the bag.
abstract final class BagBox {
  /// Everything the drawing may cover, boots and open lid included.
  static const bounds = Rect.fromLTRB(-152, -272, 104, 10);

  static const mouthY = -200.0;

  /// The side cut away so that you can see in.
  static const window = Rect.fromLTRB(-57, -182, 57, -38);

  static const under = Rect.fromLTRB(-64, -25, 66, 0);
  static const pocket = Rect.fromLTRB(-96, -118, -68, -30);
  static const side = Rect.fromLTRB(70, -238, 90, -2);
  static const ground = Rect.fromLTRB(-150, -44, -92, 0);

  static double scaleIn(Size box) => math.min(box.width / bounds.width, box.height / bounds.height);

  /// From bag units to a spot in a [box] the bag is drawn in.
  static Offset toBox(Offset unit, Size box) {
    final s = scaleIn(box);
    return Offset(
      box.width / 2 + (unit.dx - bounds.center.dx) * s,
      box.height + (unit.dy - bounds.bottom) * s,
    );
  }
}

/// Decides where everything lies in the bag.
///
/// Things go in by depth, in rows from the bottom, each row pressed together to
/// fill the width. The whole list just fits, so a half-packed bag is half full.
class BagLayout {
  BagLayout(Iterable<(String, GearLook)> list)
    : _inside = [
        for (final thing in list)
          if (thing.$2.place == GearPlace.inside) thing,
      ]..sort((a, b) => a.$2.depth.compareTo(b.$2.depth)),
      _outside = [
        for (final thing in list)
          if (thing.$2.place != GearPlace.inside) thing,
      ];

  final List<(String, GearLook)> _inside, _outside;

  /// How much smaller things are drawn so that the whole list fits.
  late final double scale = _fit();

  static const _gap = 1.6;

  /// Where each of [packed] lies, and how full the bag is, 0 to 1.
  ({Map<String, Rect> slots, double fullness}) pack(Set<String> packed) {
    final slots = <String, Rect>{
      for (final (id, look) in _outside)
        if (packed.contains(id)) id: _around(look.place),
    };
    final rows = _rows([
      for (final t in _inside)
        if (packed.contains(t.$1)) t,
    ], scale);
    var floor = BagBox.window.bottom - _gap;
    for (final row in rows) {
      final tall = _tall(row, scale);
      _layRow(row, floor, tall, slots);
      floor -= tall + _gap;
    }
    final filled = BagBox.window.bottom - floor;
    return (slots: slots, fullness: (filled / BagBox.window.height).clamp(0.0, 1.0));
  }

  static Rect _around(GearPlace place) => switch (place) {
    GearPlace.under => BagBox.under,
    GearPlace.pocket => BagBox.pocket,
    GearPlace.side => BagBox.side,
    GearPlace.ground => BagBox.ground,
    GearPlace.bag || GearPlace.inside => BagBox.window,
  };

  void _layRow(List<(String, GearLook)> row, double floor, double tall, Map<String, Rect> slots) {
    const room = BagBox.window;
    final width = room.width - _gap * 2;
    final natural = [for (final (_, look) in row) look.size.width * scale];
    final total = natural.fold(0.0, (a, b) => a + b);
    final soft = [
      for (final (i, t) in row.indexed)
        if (t.$2.soft) natural[i],
    ].fold(0.0, (a, b) => a + b);
    final gaps = _gap * (row.length - 1);

    // A nearly full row is pressed together; a few things lie loose.
    final pressed = total > width * .7;
    final stretch = pressed && soft > 0
        ? ((width - gaps - (total - soft)) / soft).clamp(.7, 1.45)
        : 1.0;
    final widths = [for (final (i, t) in row.indexed) natural[i] * (t.$2.soft ? stretch : 1)];
    final used = widths.fold(0.0, (a, b) => a + b);
    final gap = row.length < 2
        ? 0.0
        : pressed
        ? math.max(0.0, (width - used) / (row.length - 1))
        : 4.0;
    var x = room.center.dx - (used + gap * (row.length - 1)) / 2;
    for (final (i, (id, look)) in row.indexed) {
      final h = look.size.height * scale;
      final high = look.soft ? math.min(tall, h * 1.3) : h;
      slots[id] = Rect.fromLTWH(x, floor - high, widths[i], high);
      x += widths[i] + gap;
    }
  }

  static double _tall(List<(String, GearLook)> row, double s) =>
      row.fold(0.0, (most, t) => math.max(most, t.$2.size.height * s));

  static List<List<(String, GearLook)>> _rows(List<(String, GearLook)> things, double s) {
    final width = BagBox.window.width - _gap * 2;
    final rows = <List<(String, GearLook)>>[];
    var used = 0.0;
    for (final thing in things) {
      final w = thing.$2.size.width * s;
      if (rows.isEmpty || used + w > width * 1.08) {
        rows.add([]);
        used = 0;
      }
      rows.last.add(thing);
      used += w + _gap;
    }
    return rows;
  }

  double _fit() {
    var small = .3, big = 1.15;
    for (var i = 0; i < 18; i++) {
      final s = (small + big) / 2;
      final high = _rows(_inside, s).fold(_gap, (sum, row) => sum + _tall(row, s) + _gap);
      high <= BagBox.window.height ? small = s : big = s;
    }
    return small;
  }
}
