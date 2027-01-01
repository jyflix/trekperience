import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';

/// What the front of somebody's milestone says: their name, then where they
/// come from.
class StoneFace extends StatelessWidget {
  const StoneFace({required this.name, required this.city, super.key});

  final String name;
  final String city;

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+'));
    final rest = words.skip(1).join(' ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          words.first,
          style: Type.hero
              .vary(weight: 740, width: words.first.length > 8 ? 88 : 104)
              .copyWith(fontSize: 34, color: StonePaint.ink),
        ),
        if (rest.isNotEmpty)
          Text(
            rest,
            style: Type.title
                .vary(weight: 620, width: rest.length > 12 ? 86 : 100)
                .copyWith(color: StonePaint.ink),
          ),
        if (city.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(city, style: Type.label.copyWith(color: StonePaint.inkSoft)),
        ],
      ],
    );
  }
}
