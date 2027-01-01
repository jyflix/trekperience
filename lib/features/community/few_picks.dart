import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';

/// One of a few. [Segments] where every word fits in its share of the width,
/// and chips that wrap where the letters are too large for that.
class FewPicks extends StatelessWidget {
  const FewPicks({required this.options, required this.value, required this.onChanged, super.key});

  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  /// What [Segments] keeps around and between its words.
  static const _edges = 8.0, _between = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final share = (box.maxWidth - _edges) / options.length - _between;
      if (_widest(context) <= share) {
        return Segments(options: options, value: value, onChanged: onChanged);
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(:key, value: label) in options.entries)
            PickChip(label: label, picked: key == value, onTap: () => onChanged(key)),
        ],
      );
    },
  );

  double _widest(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(Type.smallStrong);
    var widest = 0.0;
    for (final label in options.values) {
      final words = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      if (words.width > widest) widest = words.width;
      words.dispose();
    }
    return widest;
  }
}
