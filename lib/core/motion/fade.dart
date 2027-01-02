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
Widget plainFade(Widget child, Animation<double> opacity) => FadeTransition(
  opacity: opacity,
  child: AnswersWhileHere(opacity, child: child),
);

/// Answers a finger only until it begins to go. Whatever fades out is out of sight
/// long before it is gone, and a second tap would still find it.
///
/// Fades that are not plain need this around what they fade.
class AnswersWhileHere extends StatelessWidget {
  const AnswersWhileHere(this.here, {required this.child, this.onceThere = false, super.key});

  /// Runs forward while [child] comes, and back while it goes.
  final Animation<double> here;

  /// Whether it does not answer on its way in either until it can be read, as a
  /// question should that nobody may answer unread.
  final bool onceThere;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: here,
    builder: (_, child) => IgnorePointer(
      ignoring: here.status == AnimationStatus.reverse || (onceThere && here.value < .5),
      child: child,
    ),
    child: child,
  );
}
