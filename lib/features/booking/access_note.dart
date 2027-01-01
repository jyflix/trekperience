import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/access_look.dart';
import '../../common/heights.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';

/// Whether people may walk here, when that was last checked, and what the
/// people who checked it found. It belongs above anything that leads to a
/// booking. Starts with what decides, whole; a tap shows all of it.
class AccessNote extends ConsumerStatefulWidget {
  const AccessNote(this.trek, {this.open = false, super.key});

  final Trek trek;
  final bool open;

  @override
  ConsumerState<AccessNote> createState() => _AccessNoteState();
}

class _AccessNoteState extends ConsumerState<AccessNote> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final c = context.palette;
    final (:tone, :icon, :words) = accessLook(trek, month: ref.watch(todayProvider).month);
    final (:lead, :rest) = splitNote(trek.accessNote);
    final folds = !widget.open && rest.isNotEmpty;
    final (bg, fg) = tone.of(c);
    final checked = DateTime.tryParse(trek.checkedOn);
    return Pressable(
      depth: .01,
      onTap: !folds ? null : () => setState(() => _open = !_open),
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
                  child: Icon(icon, size: 20, color: fg),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: words,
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
              child: HeightText(
                _open ? trek.accessNote : lead,
                style: Type.small.copyWith(color: c.ink),
              ),
            ),
            if (folds) ...[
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
