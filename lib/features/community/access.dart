import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/access_look.dart';
import '../../common/heights.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// Whether a trek can be walked at all, and since when that is known. Stands
/// next to anything here that plans one.
class AccessTag extends ConsumerWidget {
  const AccessTag(this.trekId, {this.note = false, super.key});

  final String trekId;

  /// Adds the rules in full.
  final bool note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    if (trek == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 9,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AccessSign(trek),
            Text(
              'Checked on ${Format.date(DateTime.parse(trek.checkedOn))}',
              style: Type.small.soft(context),
            ),
          ],
        ),
        if (note && trek.accessNote.isNotEmpty) ...[
          const SizedBox(height: 9),
          _Note(
            ref.heightsIn(trek.accessNote),
            lead: ref.heightsIn(splitNote(trek.accessNote).lead),
            key: ValueKey(trekId),
          ),
        ],
      ],
    );
  }
}

/// The rules in full can run to fifteen lines. What decides is there whole, and
/// the rest opens with a tap.
class _Note extends StatefulWidget {
  const _Note(this.text, {required this.lead, super.key});

  final String text;

  /// What of it is there before the tap.
  final String lead;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  static const _lines = 4;

  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = Type.body.copyWith(fontSize: 15).ink(context);
    return LayoutBuilder(
      builder: (context, box) {
        final words = TextPainter(
          text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: _lines + 1,
        )..layout(maxWidth: box.maxWidth);
        // One line more is not worth a tap.
        final long = widget.lead != widget.text && words.didExceedMaxLines;
        words.dispose();
        final text = Text(long && !_open ? widget.lead : widget.text, style: style);
        if (!long) return text;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            text,
            Pressable(
              onTap: () => setState(() => _open = !_open),
              label: _open ? 'Show less about access' : 'Read all about access',
              depth: .04,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _open ? 'Show less' : 'Read all of it',
                        style: Type.smallStrong.ink(context),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 21,
                        color: context.palette.inkSoft,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
