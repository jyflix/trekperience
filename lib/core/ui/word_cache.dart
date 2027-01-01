import 'package:material_ui/material_ui.dart';

/// Words laid out once for a painter that runs on every frame.
///
/// A painter asks for the same few labels again and again. Laying them out is
/// the slow part of drawing text, so the result is kept until [dispose], or
/// until many others have been asked for since.
class WordCache {
  final _words = <(String, TextStyle, TextScaler, double?), TextPainter>{};

  /// More than any picture shows at once, for what is being drawn must not go.
  static const room = 400;

  /// On one line, or on two when it is wider than [width].
  TextPainter of(
    String text,
    TextStyle style, {
    TextScaler scaler = TextScaler.noScaling,
    double? width,
  }) {
    final key = (text, style, scaler, width);
    final words = _words.remove(key) ?? _lay(text, style, scaler, width);
    // At the end, so that those nobody has asked for the longest come first.
    _words[key] = words;
    if (_words.length > room) _words.remove(_words.keys.first)!.dispose();
    return words;
  }

  static TextPainter _lay(String text, TextStyle style, TextScaler scaler, double? width) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: width == null ? 1 : 2,
        ellipsis: width == null ? null : '…',
        textWidthBasis: TextWidthBasis.longestLine,
      )..layout(maxWidth: width ?? double.infinity);

  void dispose() {
    for (final painter in _words.values) {
      painter.dispose();
    }
    _words.clear();
  }
}
