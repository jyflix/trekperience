import 'package:material_ui/material_ui.dart';

/// Words laid out once for a painter that runs on every frame.
///
/// A painter asks for the same few labels again and again. Laying them out is
/// the slow part of drawing text, so the result is kept until [dispose].
class WordCache {
  final _words = <(String, TextStyle, TextScaler), TextPainter>{};

  TextPainter of(String text, TextStyle style, {TextScaler scaler = TextScaler.noScaling}) =>
      _words.putIfAbsent(
        (text, style, scaler),
        () => TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout(),
      );

  void dispose() {
    for (final painter in _words.values) {
      painter.dispose();
    }
    _words.clear();
  }
}
