import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';

/// How long things may get. A campfire story is a few breaths, not a blog.
const postLimit = 600;
const commentLimit = 400;

/// Whether [text] seems to give away a phone number: ten digits or more, with
/// nothing but spaces, dashes and brackets between them.
bool mentionsPhone(String text) => _phone.hasMatch(text);

final _phone = RegExp(r'(?:\d[\s\-().]{0,2}){10,}');

/// Speaks up under something being written, but only when there is a reason:
/// the end is near, or a phone number is about to go public.
class WritingNote extends StatelessWidget {
  const WritingNote({
    required this.words,
    required this.limit,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final TextEditingController words;
  final int limit;
  final EdgeInsets padding;

  static const _near = 60;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: words,
    builder: (context, value, _) {
      final left = limit - value.text.characters.length;
      final note = switch (left) {
        0 => 'That is all that fits',
        <= _near => '$left left',
        _ when mentionsPhone(value.text) =>
          'This looks like a phone number. Everyone here can read it.',
        _ => null,
      };
      return AnimatedSize(
        duration: Motion.reduced(context) ? Duration.zero : Motion.base,
        curve: Motion.ascend,
        alignment: Alignment.topLeft,
        child: note == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: padding,
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      if (left > _near) ...[
                        Icon(Icons.visibility_outlined, size: 17, color: context.palette.warn),
                        const SizedBox(width: 7),
                      ],
                      Expanded(
                        child: Text(
                          note,
                          style: Type.smallStrong.copyWith(
                            color: left > _near ? context.palette.warn : context.palette.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      );
    },
  );
}

/// "Anita", "Anita and Rahul", "Anita, Rahul and Joel".
String listed(List<String> names) => switch (names) {
  [] => '',
  [final one] => one,
  [...final first, final last] => '${first.join(', ')} and $last',
};
