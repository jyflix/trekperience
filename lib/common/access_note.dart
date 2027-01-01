import 'package:material_ui/material_ui.dart';

import '../core/motion/grow.dart';
import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/type.dart';
import '../core/util/format.dart';
import '../domain/domain.dart';
import 'access_look.dart';
import 'heights.dart';

/// "1 Jan 2027", the day somebody last looked whether [trek] can be walked.
String checkedDay(Trek trek) {
  final day = DateTime.tryParse(trek.checkedOn);
  return day == null ? trek.checkedOn : Format.date(day);
}

/// Whether a trek can be walked at all, and as of which day. The notes are
/// long and matter, so this shows what decides, whole, and opens where it
/// stands.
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
    final (:lead, :rest) = splitNote(trek.accessNote);
    return Pressable(
      onTap: rest.isEmpty ? null : () => setState(() => _open = !_open),
      depth: .01,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AccessSign(trek),
              if (trek.checkedOn.isNotEmpty)
                Text('Checked on ${checkedDay(trek)}', style: Type.small.soft(context)),
            ],
          ),
          if (trek.accessNote.isNotEmpty) ...[
            const SizedBox(height: 9),
            Grow(
              duration: Motion.settle,
              child: HeightText(_open ? trek.accessNote : lead, style: Type.small.ink(context)),
            ),
            if (rest.isNotEmpty)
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
