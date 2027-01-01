import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// Whether people may walk a trek at the moment, and when that was last looked
/// up. Comes before anything else on a screen where dates are planned or sold.
class AccessCard extends StatefulWidget {
  const AccessCard(this.trek, {this.open = false, super.key});

  final Trek trek;

  /// Starts with the whole note showing.
  final bool open;

  @override
  State<AccessCard> createState() => _AccessCardState();
}

class _AccessCardState extends State<AccessCard> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final (tone, icon) = switch (trek.access) {
      Access.closed => (Tone.danger, Icons.block_rounded),
      Access.restricted => (Tone.warn, Icons.warning_amber_rounded),
      Access.permitOnly => (Tone.info, Icons.badge_outlined),
      Access.seasonal => (Tone.info, Icons.event_outlined),
      Access.open => (Tone.plain, Icons.info_outline_rounded),
    };
    final c = context.palette;
    final (wash, ink) = tone.of(c);
    final checked = DateTime.tryParse(trek.checkedOn);
    final hasNote = trek.accessNote.isNotEmpty;
    return Pressable(
      onTap: hasNote ? () => setState(() => _open = !_open) : null,
      depth: .012,
      focusRadius: Corners.cardAll,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        decoration: BoxDecoration(color: wash, borderRadius: Corners.cardAll),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, color: ink, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedSize(
                duration: Motion.base,
                curve: Motion.ascend,
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trek.access.label,
                      style: Type.bodyStrong.copyWith(color: c.ink, height: 1.3),
                    ),
                    if (checked != null)
                      Text('Checked on ${Format.date(checked)}', style: Type.small.soft(context)),
                    if (_open && hasNote) ...[
                      const SizedBox(height: 8),
                      Text(trek.accessNote, style: Type.small.ink(context)),
                    ],
                  ],
                ),
              ),
            ),
            if (hasNote) ...[
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _open ? .5 : 0,
                duration: Motion.base,
                child: Icon(Icons.expand_more_rounded, color: ink, size: 22),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
