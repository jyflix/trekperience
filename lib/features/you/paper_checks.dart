import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';

/// Papers to tick off, by name. Nothing is uploaded.
class PaperChecks extends StatelessWidget {
  const PaperChecks({required this.papers, required this.held, required this.onToggle, super.key});

  final List<({String name, String about})> papers;
  final Set<String> held;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => RowGroup(
    children: [
      for (final paper in papers)
        _Check(
          name: paper.name,
          about: paper.about,
          isHeld: held.contains(paper.name),
          onTap: () {
            Haptics.tick();
            onToggle(paper.name);
          },
        ),
    ],
  );
}

class _Check extends StatelessWidget {
  const _Check({
    required this.name,
    required this.about,
    required this.isHeld,
    required this.onTap,
  });

  final String name, about;
  final bool isHeld;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .012,
      selected: isHeld,
      label: about.isEmpty ? name : '$name. $about',
      focusRadius: Corners.controlAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            AnimatedContainer(
              duration: Motion.base,
              curve: Motion.ascend,
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: isHeld ? c.sun : c.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: isHeld ? c.sun : c.inkFaint, width: 1.8),
              ),
              child: AnimatedScale(
                scale: isHeld ? 1 : 0,
                duration: Motion.base,
                curve: Curves.easeOutBack,
                child: Icon(Icons.check_rounded, size: 19, color: c.onSun),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SnugText(
                    name,
                    lines: null,
                    style: Type.bodyStrong.ink(context).copyWith(height: 1.25),
                  ),
                  if (about.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(about, style: Type.small.soft(context)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
