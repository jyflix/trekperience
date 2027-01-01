import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_note.dart';
import '../../common/attempt.dart';
import '../../common/trek_stone.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'balanced.dart';
import 'large_text.dart';
import 'match_rules.dart';

/// Three treks with the reasons for each. The first has its milestone planted
/// under the scene, the others stand in line below it.
class MatchResults extends ConsumerWidget {
  const MatchResults({
    required this.matches,
    required this.answers,
    required this.onAgain,
    super.key,
  });

  /// Best first, never empty.
  final List<TrekMatch> matches;
  final MatchAnswers answers;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    String height(num metres) => Format.altitude(metres, feet: feet);
    final first = matches.first, others = matches.skip(1).toList();
    final saved = ref.watch(savedTreksProvider);
    final allSaved = matches.every((match) => saved.contains(match.trek.id));
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Winner(match: first, title: _title, answers: answers, height: height),
          if (others.isNotEmpty) ...[
            SectionTitle(others.length == 1 ? 'Or this one' : 'Or one of these'),
            for (final match in others)
              Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: Ascend(
                  order: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TrekLine(
                        trek: match.trek,
                        detail: reasonFor(match, answers, height: height),
                      ),
                      const SizedBox(height: 4),
                      AccessNote(match.trek),
                      const SizedBox(height: 8),
                      _Cautions(cautionsFor(match, answers, height: height)),
                    ],
                  ),
                ),
              ),
          ],
          if (heldBack(ref.watch(liveTreksProvider), answers, matches) case final held?) ...[
            SectionTitle(
              'What about ${[for (final wish in held.wishes) wish.word].join(' and ')}?',
            ),
            Text(held.text, style: Type.body.ink(context)),
            const SizedBox(height: 26),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              QuietButton(
                label: allSaved
                    ? 'See saved treks'
                    : (matches.length == 3 ? 'Save all three' : 'Save'),
                icon: allSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                onPressed: () =>
                    allSaved ? context.push(Routes.saved) : _saveAll(context, ref, saved),
              ),
              QuietButton(label: 'Start again', icon: Icons.replay_rounded, onPressed: onAgain),
            ],
          ),
        ],
      ),
    );
  }

  String get _title {
    final TrekMatch(:trek, :fit) = matches.first;
    final month = Format.month(answers.month);
    return switch (fit) {
      Fit.now when trek.access == Access.restricted => '${trek.name} fits, with restrictions',
      Fit.now => 'Start with ${trek.name}',
      Fit.longer =>
        'Nothing fits ${daysInWords(answers.days).toLowerCase()} in $month. '
            '${trek.name} comes closest',
      Fit.later => 'Nothing is in season in $month. ${trek.name} is worth the wait',
    };
  }

  void _saveAll(BuildContext context, WidgetRef ref, Set<String> saved) {
    final shelf = ref.read(savedTreksProvider.notifier);
    final done = attemptDo(context, () {
      for (final match in matches) {
        if (!saved.contains(match.trek.id)) shelf.toggle(match.trek.id);
      }
    });
    if (done) Haptics.land();
  }
}

class _Winner extends StatelessWidget {
  const _Winner({
    required this.match,
    required this.title,
    required this.answers,
    required this.height,
  });

  final TrekMatch match;
  final String title;
  final MatchAnswers answers;
  final String Function(num) height;

  @override
  Widget build(BuildContext context) {
    final trek = match.trek;
    final stone = _Planted(trek: trek);
    final name = Ascend(
      order: 1,
      child: Text(trek.devanagari, style: Type.hindi(17).soft(context)),
    );
    final heading = Ascend(
      order: 2,
      child: Semantics(
        header: true,
        child: SnugText(
          title,
          lines: 8,
          style: (title.length > 36 ? Type.title : Type.display).ink(context),
        ),
      ),
    );
    final facts = Ascend(
      order: 3,
      child: Text(
        '${trek.difficulty.label}, ${Format.km(trek.distanceKm)} on foot',
        style: Type.small.soft(context),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Large letters need the whole width, so only the name stays beside
        // the stone.
        if (largeText(context)) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: name),
              const SizedBox(width: 18),
              stone,
            ],
          ),
          const SizedBox(height: 14),
          heading,
          const SizedBox(height: 6),
          facts,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [name, heading, const SizedBox(height: 6), facts],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              stone,
            ],
          ),
        const SizedBox(height: 14),
        Ascend(
          order: 3,
          child: Balanced(
            child: Text(reasonFor(match, answers, height: height), style: Type.body.ink(context)),
          ),
        ),
        const SizedBox(height: 16),
        Ascend(order: 4, child: AccessNote(trek, lines: 3)),
        const SizedBox(height: 12),
        Ascend(order: 5, child: _Cautions(cautionsFor(match, answers, height: height))),
      ],
    );
  }
}

/// The milestone of the trek that won. It comes up out of the ground once the
/// land behind it has settled.
class _Planted extends StatelessWidget {
  const _Planted({required this.trek});

  final Trek trek;

  static const _width = 98.0;

  @override
  Widget build(BuildContext context) {
    final stone = ExcludeSemantics(
      child: RoadStone(
        cap: context.palette.sun,
        width: _width,
        seed: trek.scene.seed,
        onCap: Peaks(level: trek.difficulty.index + 1, color: StonePaint.ink, height: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${trek.days}',
              textScaler: TextScaler.noScaling,
              style: Type.figure(38).copyWith(color: StonePaint.ink),
            ),
            Text(
              trek.days == 1 ? 'day' : 'days',
              textScaler: TextScaler.noScaling,
              style: Type.smallStrong.copyWith(color: StonePaint.inkSoft),
            ),
          ],
        ),
      ),
    );
    // It stands on the ridge, so a part of it is above this column.
    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: .74,
      child: Motion.reduced(context)
          ? stone
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1500),
              child: stone,
              builder: (_, t, child) => ClipRect(
                clipper: const _AboveGround(),
                child: FractionalTranslation(
                  translation: Offset(
                    0,
                    1.05 * (1 - Curves.easeOutBack.transform(clamp01((t - .45) / .55))),
                  ),
                  child: child,
                ),
              ),
            ),
    );
  }
}

/// Hides what has not come out of the ground yet, and nothing at the sides.
class _AboveGround extends CustomClipper<Rect> {
  const _AboveGround();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-30, -40, size.width + 30, size.height + 2);

  @override
  bool shouldReclip(_AboveGround old) => false;
}

class _Cautions extends StatelessWidget {
  const _Cautions(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.info_outline_rounded, size: 18, color: c.warn),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(line, style: Type.small.copyWith(color: c.ink)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
