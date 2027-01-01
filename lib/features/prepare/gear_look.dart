import 'package:material_ui/material_ui.dart';

import '../../domain/domain.dart';

/// The drawings a thing on the packing list can have.
enum GearShape {
  bag,
  daypack,
  roll,
  fold,
  puff,
  sack,
  cap,
  beanie,
  glasses,
  boots,
  socks,
  sandals,
  spikes,
  gaiters,
  poles,
  bottles,
  dabba,
  tablets,
  packet,
  sachets,
  kit,
  whistle,
  foil,
  lamp,
  oximeter,
  papers,
  zipBag,
  tube,
  bank,

  /// A cloth bundle with a knot, for whatever people add themselves.
  potli,
}

/// Where a thing goes when it is packed.
enum GearPlace {
  /// In the bag, on top of whatever lies deeper.
  inside,

  /// Strapped under the bag.
  under,

  /// Standing in the side pocket.
  pocket,

  /// Strapped along the side.
  side,

  /// On your feet while you walk, so it waits beside the bag.
  ground,

  /// The bag itself.
  bag,
}

/// How one thing looks, how much room it takes and where it goes.
@immutable
class GearLook {
  const GearLook(
    this.shape,
    this.color, {
    this.size = const Size(30, 24),
    this.depth = 3.5,
    this.place = GearPlace.inside,
    this.soft = true,
  });

  final GearShape shape;
  final Color color;

  /// Room it takes, in bag units. See `BagBox`.
  final Size size;

  /// Packing order, 0 at the bottom. Sleep goes lowest, then clothes, the heavy
  /// things in the middle, and what you need on the way at the top.
  final double depth;
  final GearPlace place;

  /// Soft things are squeezed into the room there is. Hard ones keep their
  /// shape.
  final bool soft;

  /// The look of anything on the list. Things the catalogue gains later fall
  /// back to a plain sack in their category's place.
  static GearLook of(String id, [GearCategory? category]) =>
      _looks[id] ?? (category == null ? _own(id) : _plain[category]!);

  /// People's own things come tied up in cloth, each in its own colour.
  static GearLook _own(String id) => GearLook(
    GearShape.potli,
    _cloth[id.codeUnits.fold(0, (sum, c) => sum + c) % _cloth.length],
    size: const Size(30, 27),
    depth: 3.6,
  );

  static const _cloth = [_rani, _teal, _leaf, _plum, _sky];

  static const _red = Color(0xFFD63F3A);
  static const _orange = Color(0xFFEE7B34);
  static const _rani = Color(0xFFD9487D);
  static const _plum = Color(0xFF8A4F86);
  static const _blue = Color(0xFF2F6FB5);
  static const _sky = Color(0xFF5FA8D3);
  static const _teal = Color(0xFF1F8C8C);
  static const _leaf = Color(0xFF4C9A58);
  static const _khaki = Color(0xFFB09A6B);
  static const _stone = Color(0xFF7D8F9A);
  static const _steel = Color(0xFFB9C6CD);
  static const _paper = Color(0xFFF4EEDF);
  static const _leather = Color(0xFF8D5A37);
  static const _char = Color(0xFF45545F);

  static const _plain = {
    GearCategory.wear: GearLook(GearShape.fold, _stone, size: Size(36, 18), depth: 1.5),
    GearCategory.feet: GearLook(GearShape.sack, _stone, size: Size(30, 22), depth: 1.6),
    GearCategory.sleep: GearLook(GearShape.roll, _stone, size: Size(60, 26), depth: .5),
    GearCategory.eat: GearLook(GearShape.packet, _orange, size: Size(28, 20), depth: 4.4),
    GearCategory.safety: GearLook(GearShape.kit, _leaf, size: Size(28, 20), depth: 2.6),
    GearCategory.docs: GearLook(GearShape.papers, _paper, size: Size(24, 26), depth: 4.5),
    GearCategory.hygiene: GearLook(GearShape.zipBag, _sky, size: Size(28, 22), depth: 2.5),
    GearCategory.tech: GearLook(GearShape.bank, _char, size: Size(22, 26), depth: 2.4),
  };

  static const _looks = {
    // Under, beside and around the bag.
    'rucksack': GearLook(GearShape.bag, Color(0xFFFFC426), place: GearPlace.bag),
    'mat': GearLook(GearShape.roll, _blue, size: Size(132, 25), place: GearPlace.under),
    'boots': GearLook(GearShape.boots, _leather, size: Size(58, 42), place: GearPlace.ground),
    'bottles': GearLook(
      GearShape.bottles,
      _sky,
      size: Size(27, 78),
      place: GearPlace.pocket,
      soft: false,
    ),
    'poles': GearLook(
      GearShape.poles,
      _char,
      size: Size(20, 236),
      place: GearPlace.side,
      soft: false,
    ),

    // The bottom: sleep.
    'sleeping-bag-5': GearLook(GearShape.roll, _teal, size: Size(106, 32), depth: 0),
    'sleeping-bag': GearLook(GearShape.roll, _orange, size: Size(116, 40), depth: 0),
    'sleeping-bag-minus-10': GearLook(GearShape.roll, _orange, size: Size(120, 44), depth: 0),
    'sleeping-bag-minus-20': GearLook(GearShape.roll, _red, size: Size(122, 46), depth: 0),
    'sleeping-bag-arctic': GearLook(GearShape.roll, _red, size: Size(122, 46), depth: 0),

    // Clothes, and what stays packed until camp.
    'trousers': GearLook(GearShape.fold, _khaki, size: Size(42, 21), depth: 1),
    'tshirts': GearLook(GearShape.fold, _teal, size: Size(36, 19), depth: 1.1),
    'thermals': GearLook(GearShape.fold, _plum, size: Size(36, 19), depth: 1.2),
    'fleece': GearLook(GearShape.fold, _leaf, size: Size(42, 24), depth: 1.3),
    'socks': GearLook(GearShape.socks, _red, size: Size(36, 19), depth: 1.4),
    'sandals': GearLook(GearShape.sandals, _leather, size: Size(40, 18), depth: 1.5, soft: false),
    'towel': GearLook(GearShape.roll, _rani, size: Size(34, 18), depth: 1.6),

    // The heavy things, in the middle.
    'daypack': GearLook(GearShape.daypack, _blue, size: Size(36, 34), depth: 2),
    'lunch-box': GearLook(GearShape.dabba, _steel, size: Size(28, 30), depth: 2.1, soft: false),
    'power-bank': GearLook(GearShape.bank, _char, size: Size(19, 29), depth: 2.2, soft: false),
    'first-aid': GearLook(GearShape.kit, _leaf, size: Size(34, 26), depth: 2.3, soft: false),
    'microspikes': GearLook(GearShape.spikes, _orange, size: Size(34, 20), depth: 2.5, soft: false),
    'gaiters': GearLook(GearShape.gaiters, _char, size: Size(25, 27), depth: 2.55, soft: false),
    'leech-socks': GearLook(GearShape.gaiters, _paper, size: Size(25, 27), depth: 2.56),
    'toilet-kit': GearLook(GearShape.zipBag, _sky, size: Size(32, 25), depth: 2.6, soft: false),
    'dry-bags': GearLook(GearShape.sack, _teal, size: Size(32, 25), depth: 2.7),

    // Out the moment you stop.
    'padded-jacket': GearLook(GearShape.puff, _red, size: Size(50, 29), depth: 3),
    'cap-gloves': GearLook(GearShape.beanie, _plum, size: Size(30, 24), depth: 3.2, soft: false),

    // On the way, so at the top.
    'rain-jacket': GearLook(GearShape.sack, _blue, size: Size(38, 27), depth: 4),
    'over-trousers': GearLook(GearShape.sack, _char, size: Size(32, 24), depth: 4.1),
    'waste-bag': GearLook(GearShape.sack, _leaf, size: Size(23, 20), depth: 4.2),
    'snacks': GearLook(GearShape.packet, _rani, size: Size(31, 21), depth: 4.3),
    'ors': GearLook(GearShape.sachets, _sky, size: Size(24, 21), depth: 4.35, soft: false),
    'purifier': GearLook(GearShape.tablets, _teal, size: Size(14, 21), depth: 4.4, soft: false),
    'sunscreen': GearLook(GearShape.tube, _orange, size: Size(12, 25), depth: 4.45, soft: false),
    'repellent': GearLook(GearShape.tube, _leaf, size: Size(12, 25), depth: 4.46, soft: false),
    'blanket': GearLook(GearShape.foil, _steel, size: Size(24, 17), depth: 4.5),
    'id-permits': GearLook(GearShape.papers, _paper, size: Size(23, 26), depth: 4.55, soft: false),
    'medical-papers': GearLook(
      GearShape.papers,
      Color(0xFFDCE9EE),
      size: Size(22, 25),
      depth: 4.56,
      soft: false,
    ),
    'headlamp': GearLook(GearShape.lamp, _red, size: Size(28, 18), depth: 4.7, soft: false),
    'oximeter': GearLook(GearShape.oximeter, _sky, size: Size(22, 14), depth: 4.75, soft: false),
    'whistle': GearLook(GearShape.whistle, _orange, size: Size(20, 13), depth: 4.8, soft: false),
    'dark-glasses': GearLook(
      GearShape.glasses,
      _char,
      size: Size(30, 13),
      depth: 4.85,
      soft: false,
    ),
    'sunglasses': GearLook(
      GearShape.glasses,
      _leather,
      size: Size(30, 13),
      depth: 4.86,
      soft: false,
    ),
    'sun-cap': GearLook(GearShape.cap, _khaki, size: Size(34, 19), depth: 4.9, soft: false),
  };
}
