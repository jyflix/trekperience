import 'package:flutter/widgets.dart';

/// The fade for every `AnimatedSwitcher`: pass it as its `transitionBuilder`.
///
/// The fade it uses by default is keyed by its child, so going there and back
/// before the first child has gone puts the same key on screen twice, which is
/// an error.
Widget plainFade(Widget child, Animation<double> opacity) =>
    FadeTransition(opacity: opacity, child: child);
