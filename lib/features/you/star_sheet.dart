import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/reviews.dart';
import '../../domain/domain.dart';

/// Says how [trek] was, for the next person. [mine] is what they said before.
Future<void> giveStars(BuildContext context, Trek trek, {Review? mine}) async {
  final isPosted = await showTrailSheet<bool>(
    context,
    title: 'How was ${trek.name}?',
    builder: (_) => _Stars(trek: trek, mine: mine),
  );
  if (isPosted == true && context.mounted) {
    showToast(context, 'Your review is on the trek\'s page.', icon: Icons.check_rounded);
  }
}

class _Stars extends ConsumerStatefulWidget {
  const _Stars({required this.trek, required this.mine});

  final Trek trek;
  final Review? mine;

  @override
  ConsumerState<_Stars> createState() => _StarsState();
}

class _StarsState extends ConsumerState<_Stars> {
  late final _text = TextEditingController(text: widget.mine?.text);
  late int _stars = widget.mine?.rating ?? 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _post() {
    final isDone = attemptDo(
      context,
      () => ref
          .read(reviewsProvider.notifier)
          .add(trekId: widget.trek.id, rating: _stars, text: _text.text),
    );
    if (!isDone) return;
    Haptics.land();
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              Expanded(
                child: Pressable(
                  label: Format.plural(i, 'star'),
                  selected: _stars == i,
                  onTap: () => setState(() => _stars = i),
                  child: SizedBox(
                    height: 56,
                    child: TweenAnimationBuilder(
                      tween: ColorTween(end: i <= _stars ? c.sun : c.inkFaint),
                      duration: Motion.quick,
                      builder: (_, color, _) => Icon(
                        i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 44,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Entry(
          label: 'What should the next person know?',
          hint: 'Water, snow, crowds, the steep part',
          controller: _text,
          lines: 4,
          maxLength: 600,
        ),
        const SizedBox(height: 18),
        SunButton(
          label: widget.mine == null ? 'Post review' : 'Change review',
          onPressed: _stars == 0 ? null : _post,
        ),
      ],
    );
  }
}
