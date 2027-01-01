import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// A word in a sentence that can be swapped for another: "From Pune to any
/// trek".
class WordPill extends StatelessWidget {
  const WordPill(
    this.text, {
    required this.label,
    required this.picked,
    required this.onTap,
    super.key,
  });

  final String text;

  /// What a screen reader says, with enough of the sentence to make sense.
  final String label;

  /// Whether this was chosen, as opposed to still standing for anything.
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      label: label,
      focusRadius: Corners.controlAll,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.fromLTRB(15, 9, 9, 9),
        decoration: BoxDecoration(
          color: picked ? c.ink : c.surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: picked ? c.ink : c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(text, style: Type.heading.copyWith(color: picked ? c.ground : c.ink)),
            ),
            const SizedBox(width: 3),
            Icon(Icons.expand_more_rounded, size: 22, color: picked ? c.ground : c.inkSoft),
          ],
        ),
      ),
    );
  }
}

/// Words and pills that read as one sentence and wrap like one.
class PillSentence extends StatelessWidget {
  const PillSentence(this.parts, {super.key});

  /// Strings become plain words; everything else stands as it is.
  final List<Object> parts;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 9,
    runSpacing: 9,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final part in parts)
        part is Widget ? part : Text('$part', style: Type.heading.ink(context)),
    ],
  );
}
