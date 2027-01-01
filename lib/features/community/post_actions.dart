import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'shabash.dart';

/// Shabash and comments, and whatever else this kind of post can do.
class PostActions extends StatelessWidget {
  const PostActions(this.post, {required this.onComments, this.end, super.key});

  final Post post;
  final VoidCallback onComments;
  final Widget? end;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 4,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: ShabashButton(post)),
          const SizedBox(width: 20),
          _Comments(post.comments.length, onTap: onComments),
        ],
      ),
      ?end,
    ],
  );
}

class _Comments extends StatelessWidget {
  const _Comments(this.count, {required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    depth: .05,
    label: count == 0 ? 'Comment' : Format.plural(count, 'comment'),
    focusRadius: BorderRadius.circular(23),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mode_comment_outlined, size: 20, color: context.palette.inkSoft),
          const SizedBox(width: 7),
          count == 0
              ? Text('Reply', style: Type.smallStrong.soft(context))
              : RollingNumber(count, style: Type.figure(16).ink(context)),
        ],
      ),
    ),
  );
}
