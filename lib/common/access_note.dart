import 'package:material_ui/material_ui.dart';

import '../core/motion/grow.dart';
import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/util/format.dart';
import '../domain/domain.dart';

/// "1 Jan 2027", the day somebody last looked whether [trek] can be walked.
String checkedDay(Trek trek) {
  final day = DateTime.tryParse(trek.checkedOn);
  return day == null ? trek.checkedOn : Format.date(day);
}

/// Whether a trek can be walked at all, and as of which day. The notes are
/// long and matter, so this shows how one begins and opens where it stands.
class AccessNote extends StatefulWidget {
  const AccessNote(this.trek, {this.lines = 2, super.key});

  final Trek trek;

  /// How much of it shows while it is folded.
  final int lines;

  @override
  State<AccessNote> createState() => _AccessNoteState();
}

class _AccessNoteState extends State<AccessNote> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final (tone, icon) = switch (trek.access) {
      Access.closed => (Tone.danger, Icons.block_rounded),
      Access.restricted => (Tone.warn, Icons.warning_amber_rounded),
      Access.permitOnly => (Tone.info, Icons.assignment_outlined),
      // Open is not the same as safe, so it gets no green.
      Access.open || Access.seasonal => (Tone.plain, Icons.signpost_outlined),
    };
    return Pressable(
      onTap: () => setState(() => _open = !_open),
      depth: .01,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Tag(trek.access.label, tone: tone, icon: icon),
              if (trek.checkedOn.isNotEmpty)
                Text('Checked on ${checkedDay(trek)}', style: Type.small.soft(context)),
            ],
          ),
          if (trek.accessNote.isNotEmpty) ...[
            const SizedBox(height: 9),
            Grow(
              duration: Motion.settle,
              child: Text(
                trek.accessNote,
                maxLines: _open ? null : widget.lines,
                overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
                style: Type.small.ink(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text(
                _open ? 'Show less' : 'Read all of it',
                style: Type.smallStrong.copyWith(color: context.palette.sunInk),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
