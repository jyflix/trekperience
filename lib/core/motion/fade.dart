import 'package:flutter/widgets.dart';

extension Fading on Canvas {
  /// Has everything [draw] draws come out [alpha] strong, as if it were one piece.
  ///
  /// That takes a layer, for which a phone has to stop and start again. So only
  /// what is on its way in or out gets one. [area] is the place it covers.
  void faded(double alpha, Rect? area, VoidCallback draw) {
    if (alpha <= 0) return;
    alpha < 1 ? saveLayer(area, Paint()..color = Color.fromRGBO(0, 0, 0, alpha)) : save();
    draw();
    restore();
  }
}

/// The fade for every `AnimatedSwitcher`: pass it as its `transitionBuilder`.
///
/// The fade it uses by default is keyed by its child, so going there and back
/// before the first child has gone puts the same key on screen twice, which is
/// an error.
Widget plainFade(Widget child, Animation<double> opacity) =>
    FadeTransition(opacity: opacity, child: child);
