import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Two quick taps are meant for one thing: a finger comes down twice from habit,
/// or because it shakes with cold. When that thing is no longer there by the
/// second (a page or a sheet has come up over it, a sheet has closed, another
/// button has taken its place), the second does nothing. Nobody has seen yet
/// what it would press.
///
/// Stands once around the whole app. As long as the thing is still there, as
/// with a counter, a map or the keys of a keypad, every tap counts. And only a
/// tap can be lost: a thumb that picks something and scrolls on from there does
/// scroll.
class SecondTap extends SingleChildRenderObjectWidget {
  const SecondTap({required super.child, super.key});

  /// Tells two buttons apart that stand in the same place one after the other
  /// and that Flutter takes for one: [name] is what it says on them.
  static Widget named(Object name, {required Widget child}) =>
      MetaData(metaData: (SecondTap, name), child: child);

  /// Around whatever has to be held or pulled. No tap sets that off, so every
  /// finger gets through to it: nobody may hold on for help in vain.
  static Widget held({required Widget child}) => MetaData(metaData: _held, child: child);

  /// Takes no taps while it [isAsleep]. A finger has pressed nothing then, and
  /// the next one is a first again: two dead taps in a row look like a fault.
  static Widget asleep({required bool isAsleep, required Widget child}) => MetaData(
    metaData: isAsleep ? _asleep : null,
    child: AbsorbPointer(absorbing: isAsleep, child: child),
  );

  static const _held = (SecondTap, #held), _asleep = (SecondTap, #asleep);

  /// How far apart two taps can be that are meant as one. As much as a button is
  /// wide at least, for a glove is not exact.
  static const reach = 48.0;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSecondTap();
}

/// What a finger meets: the innermost thing that listens to it, and its name.
typedef _Thing = (RenderPointerListener?, Object?);

class _RenderSecondTap extends RenderProxyBox {
  /// The last tap that has pressed something. It is forgotten after a moment.
  ({Offset at, _Thing thing})? _last;
  Timer? _forget, _atTheLatest;

  /// What the newest finger has met, and whether that has only just come there.
  _Thing _met = (null, null);
  bool _isTooSoon = false;

  /// The fingers that lie still, each where it came down. Without a thing when
  /// it was too soon.
  final _down = <int, ({Offset at, _Thing? thing})>{};

  /// The fingers whose tap is kept from everybody.
  final _kept = <int, GestureArenaEntry>{};

  /// A little longer than phones allow for a double tap: a hand that shakes is
  /// slow.
  static const _afterTap = Duration(milliseconds: 350);

  /// Long enough to lift a finger from a button that had to be held, and for it
  /// to come down once more. And as long as anybody who taps on and on has to
  /// wait.
  static const _afterHold = Duration(milliseconds: 700);

  BoxHitTestResult _hitsAt(Offset position) {
    final hits = BoxHitTestResult();
    super.hitTest(hits, position: position);
    return hits;
  }

  static _Thing _thingIn(HitTestResult hits) {
    final targets = hits.path.map((entry) => entry.target);
    return (
      targets
          .whereType<RenderPointerListener>()
          // What lets a finger through is not what it means: the handle of a
          // cursor comes up over the word with the first tap.
          .where((one) => one.behavior != HitTestBehavior.translucent)
          .firstOrNull,
      targets.whereType<RenderMetaData>().firstOrNull?.metaData,
    );
  }

  /// What everything lies in that a list scrolls. Null for all that is no list.
  static RenderIgnorePointer? _insideOf(HitTestTarget? target) {
    for (Object? box = target; box is RenderProxyBox; box = box.child) {
      if (box is RenderIgnorePointer) return box.child is RenderAbstractViewport ? box : null;
    }
    return null;
  }

  /// Whether it is a list on its way. Nobody gets through to what lies in one.
  static bool _isMoving(HitTestTarget target) => _insideOf(target)?.ignoring ?? false;

  /// Whether what the last finger has pressed here has gone since.
  bool _comesTooSoon(Offset position) {
    final last = _last;
    if (last == null || (position - last.at).distance >= SecondTap.reach) return false;
    // Where the first finger was: beside it there may well be another key.
    return _thingIn(_hitsAt(last.at)) != last.thing &&
        _thingIn(_hitsAt(position)).$2 != SecondTap._held;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    _isTooSoon = _comesTooSoon(position);
    if (_isTooSoon && _hitsAt(position).path.any((hit) => _isMoving(hit.target))) {
      // It would stop a page that is being turned half-way.
      _met = (null, null);
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    final isHit = super.hitTest(result, position: position);
    _met = _thingIn(result);
    return isHit;
  }

  /// A list that was stopped, a bare place, or something that is asleep.
  bool get _pressesNothing {
    final (thing, name) = _met;
    if (name == SecondTap._asleep) return true;
    return !_isTooSoon && (thing == null || _insideOf(thing) != null);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    switch (event) {
      case PointerDownEvent():
        if (_pressesNothing) return;
        _down[event.pointer] = (at: event.localPosition, thing: _isTooSoon ? null : _met);
        if (!_isTooSoon) return;
        _kept[event.pointer] = GestureBinding.instance.gestureArena.add(
          event.pointer,
          const _Nobody(),
        );
      case PointerMoveEvent():
        final down = _down[event.pointer];
        if (down == null || (event.localPosition - down.at).distance <= kTouchSlop) return;
        _down.remove(event.pointer);
      case PointerUpEvent():
        // Whoever scrolls has won by now. Whoever waits for a tap loses it here.
        _kept.remove(event.pointer)?.resolve(GestureDisposition.accepted);
        if (_down.remove(event.pointer) case final down?) _tapped(down);
      case PointerCancelEvent():
        _kept.remove(event.pointer)?.resolve(GestureDisposition.rejected);
        // A page or a sheet has come up under a finger that is still there, and
        // nobody hears any more when it is lifted.
        if (_down.remove(event.pointer) case final down?) _tapped(down, until: _afterHold);
      default:
    }
  }

  void _tapped(({Offset at, _Thing? thing}) tap, {Duration until = _afterTap}) {
    if (tap.thing case final thing?) {
      _last = (at: tap.at, thing: thing);
      _atTheLatest?.cancel();
      _atTheLatest = Timer(_afterHold, _forgetIt);
    }
    // After one that came too soon, a third still belongs to the first. But
    // whoever taps on and on means it.
    _forget?.cancel();
    _forget = Timer(until, _forgetIt);
  }

  void _forgetIt() {
    _forget?.cancel();
    _atTheLatest?.cancel();
    _last = null;
  }

  @override
  void dispose() {
    _forgetIt();
    super.dispose();
  }
}

/// Takes the tap of a finger away from everybody else, and does nothing with it.
class _Nobody implements GestureArenaMember {
  const _Nobody();

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {}
}
