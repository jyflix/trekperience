import 'package:material_ui/material_ui.dart';

import '../../core/ui/controls.dart';

/// [Segments] for the two sides of a desk, whose labels carry a count. The
/// letters stop growing before the count is cut off.
class Sides extends StatelessWidget {
  const Sides({required this.options, required this.value, required this.onChanged, super.key});

  final Map<bool, String> options;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Segments(options: options, value: value, onChanged: onChanged),
  );
}
