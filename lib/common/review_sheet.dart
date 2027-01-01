import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/motion/pressable.dart';
import '../core/theme/palette.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/ui/layout.dart';
import '../core/util/format.dart';
import '../data/store/reviews.dart';
import '../domain/domain.dart';
import 'attempt.dart';

/// Lets someone who walked [trek] say how it was, for the next person. [mine]
/// is what they said before.
Future<void> showReviewSheet(BuildContext context, Trek trek, {Review? mine}) async {
  final posted = await showTrailSheet<bool>(
    context,
    title: 'How was ${trek.name}?',
    builder: (_) => _ReviewSheet(trek: trek, mine: mine),
  );
  if (posted == true && context.mounted) {
    showToast(
      context,
      mine == null ? 'Thank you. Your review is up.' : 'Your review is changed.',
      icon: Icons.check_rounded,
    );
  }
}

class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.trek, required this.mine});

  final Trek trek;
  final Review? mine;

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  late final _text = TextEditingController(text: widget.mine?.text);
  late int _stars = widget.mine?.rating ?? 0;
  String? _refusal;

  static const _words = [
    'Tap a star',
    'Not for me',
    'Not great',
    'Good',
    'Very good',
    'I would go again',
  ];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _post() {
    final refusal = refusalOf(
      () => ref
          .read(reviewsProvider.notifier)
          .add(trekId: widget.trek.id, rating: _stars, text: _text.text),
    );
    if (refusal != null) {
      setState(() => _refusal = refusal);
      return;
    }
    Haptics.land();
    Navigator.of(context).pop(true);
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
                  onTap: () => setState(() {
                    _stars = i;
                    _refusal = null;
                  }),
                  child: SizedBox(
                    height: 56,
                    child: AnimatedScale(
                      // They light up one after the other.
                      duration: Duration(milliseconds: 160 + i * 45),
                      curve: Motion.ascend,
                      scale: i <= _stars ? 1 : .86,
                      child: Icon(
                        i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 44,
                        color: i <= _stars ? c.sun : c.inkFaint,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(_words[_stars], textAlign: TextAlign.center, style: Type.smallStrong.soft(context)),
        const SizedBox(height: 16),
        Entry(
          label: 'What should the next person know?',
          hint: 'Water, snow, crowds, the steep part',
          controller: _text,
          lines: 4,
          maxLength: 600,
        ),
        if (_refusal case final refusal?) ...[
          const SizedBox(height: 10),
          Semantics(liveRegion: true, child: Text(refusal, style: Type.smallStrong.tint(c.danger))),
        ],
        const SizedBox(height: 18),
        SunButton(
          label: widget.mine == null ? 'Post review' : 'Change review',
          onPressed: _stars == 0 ? null : _post,
        ),
      ],
    );
  }
}
