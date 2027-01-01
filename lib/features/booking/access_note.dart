import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// Whether people may walk here, when that was last checked, and what the
/// people who checked it found. It belongs above anything that leads to a
/// booking. Starts folded to a few lines; a tap shows all of it.
class AccessNote extends StatefulWidget {
  const AccessNote(this.trek, {this.open = false, super.key});

  final Trek trek;
  final bool open;

  @override
  State<AccessNote> createState() => _AccessNoteState();
}

class _AccessNoteState extends State<AccessNote> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final c = context.palette;
    final tone = switch (trek.access) {
      Access.open => Tone.plain,
      Access.seasonal || Access.permitOnly => Tone.info,
      Access.restricted => Tone.warn,
      Access.closed => Tone.danger,
    };
    final (bg, fg) = tone.of(c);
    final checked = DateTime.tryParse(trek.checkedOn);
    return Pressable(
      depth: .01,
      onTap: widget.open ? null : () => setState(() => _open = !_open),
      focusRadius: Corners.cardAll,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: tone == Tone.plain ? c.surface : bg,
          borderRadius: Corners.cardAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    switch (trek.access) {
                      Access.open => Icons.signpost_outlined,
                      Access.seasonal => Icons.calendar_month_outlined,
                      Access.permitOnly => Icons.badge_outlined,
                      Access.restricted => Icons.warning_amber_rounded,
                      Access.closed => Icons.block_rounded,
                    },
                    size: 20,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: trek.access.label,
                      style: Type.label.copyWith(color: tone == Tone.plain ? c.ink : fg),
                      children: [
                        if (checked != null)
                          TextSpan(
                            text: '\nChecked on ${Format.date(checked)}',
                            style: Type.small.copyWith(color: c.inkSoft),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Grow(
              duration: Motion.settle,
              child: Text(
                trek.accessNote,
                maxLines: _open ? null : 2,
                overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
                style: Type.small.copyWith(color: c.ink),
              ),
            ),
            if (!widget.open) ...[
              const SizedBox(height: 6),
              Text(
                _open ? 'Show less' : 'Read all of it',
                style: Type.smallStrong.copyWith(color: c.ink),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
