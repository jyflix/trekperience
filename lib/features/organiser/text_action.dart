import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';

/// A word that does something, for actions too small for a button. Its reach
/// is taller than it looks.
class TextAction extends StatelessWidget {
  const TextAction({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(label, style: Type.smallStrong.copyWith(color: context.palette.sunInk)),
        ),
      ),
    ),
  );
}
