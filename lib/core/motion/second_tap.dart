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
/// with a counter, a map or the keys of a keypad, every tap counts.
class SecondTap extends SingleChildRenderObjectWidget {
  const SecondTap({required super.child, super.key});

  /// Tells two buttons apart that stand in the same place one after the other
  /// and that Flutter takes for one: [name] is what it says on them.
  static Widget named(Object name, {required Widget child}) =>
      MetaData(metaData: (SecondTap, name), child: child);

  /// Around whatever has to be held or pulled. No tap sets that off, so every
  /// finger gets through to it: nobody may hold on for help in vain.
  static Widget held({required Widget child}) => MetaData(metaData: _held, child: child);

  static const _held = (SecondTap, #held);

  /// How far apart two taps can be that are meant as one. As much as a button is
  /// wide at least, for a glove is not exact.
  static const reach = 48.0;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSecondTap();
}

/// What a finger meets: the innermost thing that listens to it, and its name.
typedef _Thing = (RenderPointerListener?, Object?);

class _RenderSecondTap extends RenderProxyBox {
  /// The last tap. It is forgotten after a moment.
  ({Offset at, _Thing thing})? _last;
  Timer? _forget;

  /// What the newest finger has met. Null when it was not let through.
  _Thing? _met;

  /// The fingers that lie still, each where it came down.
  final _down = <int, ({Offset at, _Thing? thing})>{};

  /// A little longer than phones allow for a double tap: a hand that shakes is
  /// slow.
  static const _afterTap = Duration(milliseconds: 350);

  /// Long enough to lift a finger from a button that had to be held, and for it
  /// to come down once more.
  static const _afterHold = Duration(milliseconds: 700);

  static _Thing _thingIn(HitTestResult hits) {
    final targets = hits.path.map((entry) => entry.target);
    return (
      targets.whereType<RenderPointerListener>().firstOrNull,
      targets.whereType<RenderMetaData>().firstOrNull?.metaData,
    );
  }

  _Thing _thingAt(Offset position) {
    final hits = BoxHitTestResult();
    super.hitTest(hits, position: position);
    return _thingIn(hits);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_last case final last? when (position - last.at).distance < SecondTap.reach) {
      // Where the first finger was: beside it there may well be another key.
      if (_thingAt(last.at) != last.thing && _thingAt(position).$2 != SecondTap._held) {
        _met = null;
        result.add(BoxHitTestEntry(this, position));
        return true;
      }
    }
    final isHit = super.hitTest(result, position: position);
    _met = _thingIn(result);
    return isHit;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    switch (event) {
      case PointerDownEvent():
        _down[event.pointer] = (at: event.localPosition, thing: _met);
      case PointerMoveEvent():
        final down = _down[event.pointer];
        if (down == null || (event.localPosition - down.at).distance <= kTouchSlop) return;
        _down.remove(event.pointer);
      case PointerUpEvent():
        if (_down.remove(event.pointer) case final down?) _tapped(down);
      case PointerCancelEvent():
        // A page or a sheet has come up under a finger that is still there, and
        // nobody hears any more when it is lifted.
        if (_down.remove(event.pointer) case final down?) _tapped(down, until: _afterHold);
      default:
    }
  }

  void _tapped(({Offset at, _Thing? thing}) tap, {Duration until = _afterTap}) {
    // After one that was not let through, a third still belongs to the first.
    if (tap.thing case final thing?) _last = (at: tap.at, thing: thing);
    _forget?.cancel();
    _forget = Timer(until, () => _last = null);
  }

  @override
  void dispose() {
    _forget?.cancel();
    super.dispose();
  }
}
