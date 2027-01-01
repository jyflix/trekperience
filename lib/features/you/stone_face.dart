import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';

/// What the front of somebody's milestone says: their name, then where they
/// come from. Every line is fitted by itself: a long first name takes two lines
/// before it gets small, and the short words below it keep their size.
class StoneFace extends StatelessWidget {
  const StoneFace({required this.name, required this.city, required this.room, super.key});

  final String name;
  final String city;

  /// How wide a line may be.
  final double room;

  /// No word gets smaller than this. What is still too long ends in dots.
  static const double least = 11;

  static double roomOn(double stoneWidth) => stoneWidth * .8;

  @override
  Widget build(BuildContext context) {
    final (first, rest) = _parts(name);
    return SizedBox(
      width: room,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(context, first, _first, lines: 2),
          if (rest.isNotEmpty) _line(context, rest, _rest),
          if (city.isNotEmpty) ...[
            const SizedBox(height: 10),
            _line(context, city, Type.label.copyWith(color: StonePaint.inkSoft)),
          ],
        ],
      ),
    );
  }

  static final _first = Type.hero
      .vary(weight: 740, width: 104)
      .copyWith(fontSize: 34, color: StonePaint.ink);
  static final _rest = Type.title.vary(weight: 620, width: 100).copyWith(color: StonePaint.ink);

  Widget _line(BuildContext context, String text, TextStyle style, {int lines = 1}) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: _fitted(text, style.asThePhoneHasIt(context), room, lines),
  );

  static (String, String) _parts(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    return (words.first, words.skip(1).join(' '));
  }

  /// Whether [name] is broken up or cut off on a stone, so that it should also
  /// be written out nearby.
  static bool isTight(BuildContext context, String name, double room) {
    final (first, rest) = _parts(name);
    bool fits(String text, TextStyle style, int lines) =>
        _fits(text, _fitted(text, style.asThePhoneHasIt(context), room, lines), room, 1);
    return !fits(first, _first, 2) || !fits(rest, _rest, 1);
  }

  /// [style], first narrower and then smaller, until [text] fits. It only breaks
  /// into a second line when one would make it very small.
  static TextStyle _fitted(String text, TextStyle style, double room, int lines) {
    final size = style.fontSize!;
    for (var used = 1; used <= lines; used++) {
      final smallest = used < lines ? size * .55 : least;
      for (var now = size; now >= smallest; now--) {
        for (final width in const [104.0, 90.0, 76.0]) {
          final way = style.vary(width: width).copyWith(fontSize: now);
          if (_fits(text, way, room, used)) return way;
        }
      }
    }
    return style.vary(width: 76).copyWith(fontSize: least);
  }

  static bool _fits(String text, TextStyle style, double room, int lines) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: lines,
    )..layout(maxWidth: lines == 1 ? double.infinity : room);
    final fits = !painter.didExceedMaxLines && painter.width <= room;
    painter.dispose();
    return fits;
  }
}
