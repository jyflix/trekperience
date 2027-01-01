import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/person.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/journal.dart';
import '../../data/store/reviews.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access_panel.dart';

/// What people thought of it after they had walked it. Only they can add to it.
class ReviewsSection extends ConsumerStatefulWidget {
  const ReviewsSection({required this.trek, super.key});

  final Trek trek;

  @override
  ConsumerState<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends ConsumerState<ReviewsSection> {
  bool _all = false;

  static const _few = 2;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final reviews = ref.watch(reviewsForProvider(trek.id));
    final me = ref.watch(currentUserProvider)?.id;
    final mine = reviews.where((review) => review.authorId == me).firstOrNull;
    final may = ref.watch(guardProvider).can(Permission.reviewTreks);
    final walked = ref.watch(passportProvider).stamps.any((stamp) => stamp.trekId == trek.id);
    final shown = _all ? reviews : reviews.take(_few).toList();
    return Padding(
      padding: Space.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            'After the walk',
            padding: const EdgeInsets.only(top: 38, bottom: 12),
            action: !may || !walked
                ? null
                : mine == null
                ? 'Write a review'
                : 'Change yours',
            onAction: () => _write(context, mine),
          ),
          if (reviews.isEmpty)
            Text('Nobody has reviewed it yet.', style: Type.body.soft(context))
          else ...[
            _Summary(reviews: reviews),
            const SizedBox(height: 10),
            for (final (i, review) in shown.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
              _ReviewEntry(review: review, mine: review.authorId == me),
            ],
          ],
          if (shown.length < reviews.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextAction(
                label: 'Show all ${reviews.length} reviews',
                onTap: () => setState(() => _all = true),
              ),
            ),
          if (may && !walked) ...[
            const SizedBox(height: 10),
            Text('You can write one when you have walked it.', style: Type.small.soft(context)),
          ],
        ],
      ),
    );
  }

  Future<void> _write(BuildContext context, Review? mine) => showTrailSheet<void>(
    context,
    title: 'How was ${widget.trek.name}?',
    builder: (_) => _WriteReview(trek: widget.trek, mine: mine),
  );
}

/// The average, and how the marks spread around it.
class _Summary extends StatelessWidget {
  const _Summary({required this.reviews});

  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final average = reviews.fold(0, (sum, review) => sum + review.rating) / reviews.length;
    final counts = [
      for (var stars = 5; stars >= 1; stars--)
        reviews.where((review) => review.rating == stars).length,
    ];
    final most = counts.reduce(math.max);
    return Row(
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(average.toStringAsFixed(1), style: Type.figure(52).ink(context)),
              const SizedBox(height: 4),
              Text(
                'of 5, from ${Format.plural(reviews.length, 'walker')}',
                style: Type.small.soft(context),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Semantics(
            label: [
              for (final (i, count) in counts.indexed)
                if (count > 0) '$count gave ${5 - i}',
            ].join(', '),
            excludeSemantics: true,
            child: Reveal(
              builder: (context, t) => Column(
                children: [
                  for (final (i, count) in counts.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 14,
                            child: Text(
                              '${5 - i}',
                              style: Type.caption.soft(context),
                              textScaler: TextScaler.noScaling,
                            ),
                          ),
                          Expanded(
                            child: SizedBox(
                              height: 7,
                              child: CustomPaint(painter: _Bar(count / most * t, c.sun, c.sunken)),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Bar extends CustomPainter {
  const _Bar(this.share, this.color, this.track);

  final double share;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = track);
    if (share <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, math.max(size.height, size.width * share), size.height),
        r,
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Bar old) => old.share != share || old.color != color || old.track != track;
}

class _ReviewEntry extends ConsumerWidget {
  const _ReviewEntry({required this.review, required this.mine});

  final Review review;
  final bool mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final author = ref.watch(userByIdProvider(review.authorId));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(child: PersonAvatar(review.authorId, size: 34)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mine ? 'You' : author?.name ?? 'Someone who has left',
                      style: Type.smallStrong.ink(context),
                    ),
                    Text(
                      Format.ago(review.at, ref.read(clockProvider)()),
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
              Stars(review.rating),
            ],
          ),
          if (review.text.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(review.text, style: Type.body.ink(context)),
          ],
        ],
      ),
    );
  }
}

class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key});

  final int rating;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$rating of 5 stars',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            Icons.star_rounded,
            size: 17,
            color: i <= rating ? context.palette.sun : context.palette.line,
          ),
      ],
    ),
  );
}

class _WriteReview extends ConsumerStatefulWidget {
  const _WriteReview({required this.trek, required this.mine});

  final Trek trek;
  final Review? mine;

  @override
  ConsumerState<_WriteReview> createState() => _WriteReviewState();
}

class _WriteReviewState extends ConsumerState<_WriteReview> {
  late final _text = TextEditingController(text: widget.mine?.text);
  late int _rating = widget.mine?.rating ?? 0;
  String? _error;

  static const _words = ['', 'Not for me', 'Not great', 'Good', 'Very good', 'I would go again'];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Pressable(
                  label: Format.plural(i, 'star'),
                  selected: _rating == i,
                  onTap: () => setState(() {
                    _rating = i;
                    _error = null;
                  }),
                  child: SizedBox.square(
                    dimension: 54,
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: i <= _rating ? c.sun : c.line),
                      duration: Motion.quick,
                      builder: (_, color, _) => Icon(Icons.star_rounded, size: 46, color: color),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(_rating == 0 ? 'Tap a star' : _words[_rating], style: Type.smallStrong.soft(context)),
        const SizedBox(height: 18),
        Entry(
          label: 'What should the next person know?',
          controller: _text,
          hint: 'The camp below the ridge is the windy one',
          lines: 4,
          maxLength: 600,
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 10),
          Text(error, style: Type.smallStrong.tint(c.danger)),
        ],
        const SizedBox(height: 18),
        SunButton(label: widget.mine == null ? 'Post the review' : 'Save', onPressed: _post),
      ],
    );
  }

  void _post() {
    try {
      ref
          .read(reviewsProvider.notifier)
          .add(trekId: widget.trek.id, rating: _rating, text: _text.text);
    } on StoreRefusal catch (refusal) {
      setState(() => _error = refusal.message);
      return;
    }
    Haptics.land();
    Navigator.of(context).pop();
    showToast(context, 'Thank you. Your review is up.', icon: Icons.check_rounded);
  }
}
