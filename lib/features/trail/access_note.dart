import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// "1 Jan 2027", the day somebody last looked whether [trek] can be walked.
String checkedDay(Trek trek) {
  final day = DateTime.tryParse(trek.checkedOn);
  return day == null ? trek.checkedOn : Format.date(day);
}

/// Whether a trek can be walked at all, and as of when. It comes before any
/// way to set out. The note is long and matters, so it shows its beginning and
/// opens where it stands.
class AccessNote extends StatefulWidget {
  const AccessNote(this.trek, {super.key});

  final Trek trek;

  @override
  State<AccessNote> createState() => _AccessNoteState();
}

class _AccessNoteState extends State<AccessNote> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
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
              Tag(
                trek.access.label,
                tone: switch (trek.access) {
                  Access.closed => Tone.danger,
                  Access.restricted => Tone.warn,
                  Access.permitOnly => Tone.info,
                  // Open is not the same as safe, so it gets no green.
                  Access.open || Access.seasonal => Tone.plain,
                },
                icon: switch (trek.access) {
                  Access.closed => Icons.block_rounded,
                  Access.restricted => Icons.warning_amber_rounded,
                  Access.permitOnly => Icons.assignment_outlined,
                  Access.open || Access.seasonal => Icons.signpost_outlined,
                },
              ),
              Text('Checked on ${checkedDay(trek)}', style: Type.small.soft(context)),
            ],
          ),
          const SizedBox(height: 9),
          AnimatedSize(
            duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
            curve: Motion.ascend,
            alignment: Alignment.topCenter,
            child: Text(
              trek.accessNote,
              maxLines: _open ? null : 2,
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
      ),
    );
  }
}
