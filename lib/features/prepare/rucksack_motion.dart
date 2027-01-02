import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import 'gear_look.dart';
import 'rucksack_layout.dart';
import 'spring.dart';

/// One thing in the bag, falling into it, or on its way out.
class BagThing {
  BagThing(this.id, this.look, this.grams, this.slot) : at = slot.center, size = slot.size;

  final String id;
  final GearLook look;
  final int grams;
  Rect slot;
  Offset at;
  Size size;
  Offset speed = Offset.zero;
  bool falling = false, leaving = false;

  /// 1 solid, 0 gone.
  double shown = 1;
  final squash = Spring(520, 20);

  bool get atRest =>
      !falling &&
      !leaving &&
      squash.atRest &&
      (at - slot.center).distanceSquared < .04 &&
      speed.distanceSquared < 1;
}

/// Something between the list and the bag.
class BagFlight {
  BagFlight(this.id, this.look, this.from, {this.home, this.onHome});

  final String id;
  final GearLook look;

  /// Where it lifted off, in the space the flights are drawn in.
  final Rect from;

  /// Set when it was let go too early and goes back to its line in the list.
  final Rect? home;
  final VoidCallback? onHome;
  double t = 0;
}

/// Everything that moves while packing, on a single ticker that sleeps when
/// nothing does.
class RucksackMotion extends ChangeNotifier {
  RucksackMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// With reduced motion things are simply where they belong.
  bool still = false;

  final Map<String, BagThing> things = {};
  final List<BagFlight> flights = [];

  /// How far a landing presses the bag down.
  final sag = Spring(380, 15);

  /// 0 open, 1 closed.
  final lid = Spring(110, 15);
  final fullness = Spring(80, 15);

  /// The bag is bare canvas until it is packed itself: then it gets its colour.
  final colour = Spring(34, 12);

  /// Above 0 while something is held over the bag.
  final welcome = Spring(260, 20);

  /// 0 standing on the ground, 1 standing on a rolled mat.
  final raised = Spring(150, 17);

  /// How far below its place on the mat the bag stands, in bag units.
  double get drop => (1 - raised.value) * 21;

  Map<String, Rect> _slots = const {};
  Map<String, (GearLook, int)> _looks = const {};
  bool _ready = false;
  bool _shown = false;

  static const _step = 1 / 120;
  static const flightSeconds = .46;

  /// Brings the bag in line with what is packed. The first time everything is
  /// already there; after that new things drop in from above, unless [launch]
  /// has sent them on their way.
  void show({
    required Map<String, (GearLook, int)> looks,
    required Map<String, Rect> slots,
    required double full,
    required bool ready,
  }) {
    _looks = looks;
    _slots = slots;
    _ready = ready;
    final atOnce = still || !_shown;

    for (final thing in [...things.values]) {
      if (slots.containsKey(thing.id) || thing.leaving) continue;
      if (atOnce) {
        things.remove(thing.id);
      } else {
        thing
          ..leaving = true
          ..falling = false;
      }
    }
    flights.removeWhere((flight) => flight.home == null && !slots.containsKey(flight.id));
    var order = 0;
    for (final MapEntry(key: id, value: slot) in slots.entries) {
      final there = things[id];
      if (there != null && !there.leaving) {
        there.slot = slot;
        if (atOnce) {
          there
            ..at = slot.center
            ..size = slot.size;
        }
      } else if (atOnce) {
        final (look, grams) = looks[id]!;
        things[id] = BagThing(id, look, grams, slot);
      } else if (!_inTheAir(id)) {
        _arrive(id, order: order++);
      }
    }

    fullness.target = full;
    colour.target = _hasBag ? 1 : 0;
    raised.target = _hasMat ? 1 : 0;
    if (atOnce) {
      fullness.jump(full);
      colour.jump(colour.target);
      raised.jump(raised.target);
      lid.jump(ready ? 1 : 0);
      if (!_shown && !still) sag.speed = 1.1;
    }
    _shown = true;
    _wake();
  }

  bool get _hasBag => _has(GearPlace.bag);
  bool get _hasMat => _has(GearPlace.under);

  bool _has(GearPlace place) =>
      _slots.keys.any((id) => _looks[id]?.$1.place == place && !_inTheAir(id));

  bool _inTheAir(String id) => flights.any((flight) => flight.id == id);

  Rect? slotOf(String id) => _slots[id];

  /// Sends [id] from the list to the bag. Call it just before ticking it.
  void launch(String id, GearLook look, Rect from) {
    if (still) return;
    // It may still be on its way back to the list, and its line waits for it.
    for (final flight in [...flights]) {
      if (flight.id != id) continue;
      flights.remove(flight);
      flight.onHome?.call();
    }
    flights.add(BagFlight(id, look, from));
    _wake();
  }

  /// Carries something back to the list, and says so when it is there.
  void sendHome(String id, GearLook look, Rect from, Rect home, VoidCallback landed) {
    if (still) return landed();
    flights.add(BagFlight(id, look, from, home: home, onHome: landed));
    _wake();
  }

  void hover(bool over) {
    welcome.target = over ? 1 : 0;
    if (still) welcome.jump(0);
    _wake();
  }

  void _wake() {
    if (still) {
      notifyListeners();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, .1);
    _last = now;
    for (var left = dt; left > 1e-6; left -= _step) {
      _advance(math.min(left, _step));
    }
    if (_asleep) _ticker.stop();
    notifyListeners();
  }

  bool get _busy => flights.isNotEmpty || things.values.any((t) => t.falling || t.leaving);

  bool get _asleep =>
      !_busy && things.values.every((t) => t.atRest) && _springs.every((spring) => spring.atRest);

  late final _springs = [sag, lid, fullness, colour, welcome, raised];

  void _advance(double dt) {
    for (final flight in [...flights]) {
      flight.t += dt / flightSeconds;
      if (flight.t < 1) continue;
      flights.remove(flight);
      flight.home == null ? _arrive(flight.id) : flight.onHome?.call();
    }
    for (final thing in [...things.values]) {
      _move(thing, dt);
      if (thing.shown <= 0) things.remove(thing.id);
    }

    final wasOpen = lid.value < .96;
    lid.target = _ready && !_busy && welcome.target == 0 ? 1 : 0;
    for (final spring in _springs) {
      spring.step(dt);
    }
    if (wasOpen && lid.value >= .96 && lid.target == 1) {
      sag.speed += 1.4;
      Haptics.land();
    }
  }

  /// Lets go of [id] above the bag. Several at once come down one after another.
  void _arrive(String id, {int order = 0}) {
    final slot = _slots[id];
    final (look, grams) = _looks[id] ?? (null, 0);
    if (slot == null || look == null) return;
    if (look.place == GearPlace.bag) {
      colour.target = 1;
      _thud(grams);
      return;
    }
    final thing = BagThing(id, look, grams, slot);
    if (look.place == GearPlace.inside) {
      thing
        ..falling = true
        ..at = Offset(slot.center.dx * .4, BagBox.mouthY - 26 - order * 30)
        ..speed = const Offset(0, 120);
    } else {
      if (look.place == GearPlace.under) raised.target = 1;
      _land(thing, 300);
    }
    things[id] = thing;
  }

  void _move(BagThing thing, double dt) {
    thing.squash.step(dt);
    thing.size = Size.lerp(thing.size, thing.slot.size, 1 - math.exp(-dt * 14))!;
    final home = thing.slot.center;
    if (thing.leaving) {
      thing.at += Offset(0, -820 * dt);
      final outside = thing.look.place != GearPlace.inside;
      if (outside || thing.at.dy < BagBox.mouthY) thing.shown -= dt * 6;
    } else if (thing.falling) {
      thing
        ..speed += Offset(0, 3000 * dt)
        ..at += Offset((home.dx - thing.at.dx) * 12 * dt, thing.speed.dy * dt);
      if (thing.at.dy >= home.dy) {
        thing.at = Offset(thing.at.dx, home.dy);
        if (thing.speed.dy > 260) {
          _land(thing, thing.speed.dy);
          thing.speed = Offset(0, -thing.speed.dy * .2);
        } else {
          thing
            ..falling = false
            ..speed = Offset.zero;
        }
      }
    } else {
      final pull = (home - thing.at) * 210 - thing.speed * 22;
      thing
        ..speed += pull * dt
        ..at += thing.speed * dt;
    }
  }

  void _land(BagThing thing, double speed) {
    thing.squash.speed += speed / 90;
    _thud(thing.grams);
  }

  void _thud(int grams) {
    sag.speed += .35 + clamp01(grams / 1600) * .95;
    grams > 500 ? Haptics.land() : Haptics.tick();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
