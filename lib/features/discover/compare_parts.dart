import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../common/heights.dart';
import '../../common/trek_stone.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'compare_facts.dart';
import 'trek_status.dart';
import 'twin_profile.dart';

/// Everything there is to say about two treks, the answer first.
class Comparison extends ConsumerWidget {
  const Comparison({required this.a, required this.b, required this.month, this.me, super.key});

  final Trek a, b;
  final int month;

  /// Null for someone who has not told us anything to judge by.
  final AppUser? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    String height(num metres) => Format.altitude(metres, feet: feet);
    final me = this.me;
    final readyA = me == null ? null : ReadinessScore.forTrek(me, a);
    final readyB = me == null ? null : ReadinessScore.forTrek(me, b);
    final answer = answerFor(a, b, month: month, height: height, readyA: readyA, readyB: readyB);
    final apart = differencesBetween(a, b, month: month, height: height);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: Ascend.all([
        _AnswerBlock(answer, judged: me != null),
        for (final trek in [a, b])
          if (shutNote(trek) != null || avalancheAlert(trek, month))
            _AccessNotice(trek, month: month, key: ValueKey('shut ${trek.id}')),
        const SectionTitle('The climb, on one scale'),
        TwinProfile(a: a, b: b, feet: feet),
        const SectionTitle('What sets them apart'),
        if (apart.isEmpty)
          Text(
            'Very little. They are about as high, as long and as hard as each other.',
            style: Type.body.ink(context),
          )
        else
          _Differences(apart.take(5).toList()),
        const SectionTitle('Side by side', padding: EdgeInsets.only(top: 30, bottom: 4)),
        _Figures(
          a: a,
          b: b,
          rows: figuresOf(a, b, height: height, readyA: readyA, readyB: readyB),
        ),
        const SectionTitle('When to go'),
        _Seasons(a: a, b: b, month: month),
        const SectionTitle('Look closer'),
        _Doors(a: a, b: b),
      ]),
    );
  }
}

/// Which one, and why.
class _AnswerBlock extends StatelessWidget {
  const _AnswerBlock(this.answer, {required this.judged});

  final Answer answer;
  final bool judged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 14),
      Semantics(
        header: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.35,
          child: SnugText(answer.title, lines: null, style: Type.display.ink(context)),
        ),
      ),
      const SizedBox(height: 10),
      HeightText(answer.why, style: Type.body.ink(context)),
      if (!judged) ...[
        const SizedBox(height: 14),
        QuietButton(
          label: 'Find out which suits me',
          icon: Icons.alt_route_rounded,
          onPressed: () => context.push(Routes.match),
        ),
      ],
    ],
  );
}

/// Why a trek cannot simply be walked now, in the words of whoever checked.
class _AccessNotice extends StatefulWidget {
  const _AccessNotice(this.trek, {required this.month, super.key});

  final Trek trek;
  final int month;

  @override
  State<_AccessNotice> createState() => _AccessNoticeState();
}

class _AccessNoticeState extends State<_AccessNotice> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final trek = widget.trek;
    final on = DateTime.tryParse(trek.checkedOn);
    final (:lead, :rest) = splitNote(trek.accessNote);
    final look = accessLook(trek, month: widget.month);
    final (wash, ink) = look.tone.of(c);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Panel(
        color: wash,
        padding: EdgeInsets.fromLTRB(18, 15, 18, rest.isEmpty ? 15 : 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(look.icon, size: 21, color: ink),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${trek.name}: ${look.words.toLowerCase()}',
                    style: Type.heading.tint(ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Grow(
              duration: Motion.settle,
              child: SizedBox(
                width: double.infinity,
                child: HeightText(_all ? trek.accessNote : lead, style: Type.body.ink(context)),
              ),
            ),
            if (on != null) ...[
              const SizedBox(height: 7),
              Text(
                'Checked on ${Format.date(on)}. Ask again before you travel.',
                style: Type.small.soft(context),
              ),
            ],
            if (rest.isNotEmpty)
              Pressable(
                onTap: () => setState(() => _all = !_all),
                label: '${_all ? 'Show less' : 'Read all'} about ${trek.name}',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 24, 14),
                  child: Text(
                    _all ? 'Show less' : 'Read all',
                    style: Type.smallStrong.ink(context),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The differences as sentences, the biggest in large type.
class _Differences extends StatelessWidget {
  const _Differences(this.found);

  final List<Difference> found;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, difference) in found.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 11),
          child: Text.rich(
            TextSpan(
              text: difference.lead,
              children: [
                TextSpan(
                  text: difference.strong,
                  style: TextStyle(color: context.palette.ink).vary(weight: i == 0 ? 720 : 660),
                ),
                TextSpan(text: difference.rest),
              ],
            ),
            style: i == 0
                ? Type.title.soft(context).vary(weight: 480).copyWith(height: 1.28)
                : Type.body.soft(context),
          ),
        ),
    ],
  );
}

/// Both treks fact by fact. The easier or cheaper one carries a tick and says
/// in what.
class _Figures extends StatelessWidget {
  const _Figures({required this.a, required this.b, required this.rows});

  final Trek a, b;
  final List<FigureRow> rows;

  @override
  Widget build(BuildContext context) {
    final on = DateTime.tryParse(
      a.checkedOn.compareTo(b.checkedOn) < 0 ? a.checkedOn : b.checkedOn,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _pair(
          SnugText(a.name, lines: null, style: Type.smallStrong.soft(context)),
          SnugText(b.name, lines: null, style: Type.smallStrong.soft(context)),
        ),
        const SizedBox(height: 12),
        for (final row in rows) ...[
          Divider(height: 1, thickness: 1, color: context.palette.line),
          Semantics(
            container: true,
            excludeSemantics: true,
            label: [
              row.label,
              '${a.name} ${row.a}${row.better == Side.a ? ', ${row.mark}' : ''}',
              '${b.name} ${row.b}${row.better == Side.b ? ', ${row.mark}' : ''}',
            ].join('. '),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 11, 0, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(row.label, style: Type.small.soft(context)),
                  const SizedBox(height: 4),
                  _pair(
                    _Value(row.a, row.detailA, row.better == Side.a ? row.mark : null),
                    _Value(row.b, row.detailB, row.better == Side.b ? row.mark : null),
                  ),
                ],
              ),
            ),
          ),
        ],
        Divider(height: 1, thickness: 1, color: context.palette.line),
        const SizedBox(height: 12),
        Text(
          [
            'Hours on foot are estimates.',
            if (on != null)
              'Access was checked on ${Format.date(on)}, so ask again before you travel.',
          ].join(' '),
          style: Type.small.soft(context),
        ),
      ],
    );
  }

  Widget _pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 16),
      Expanded(child: right),
    ],
  );
}

class _Value extends StatelessWidget {
  const _Value(this.value, this.detail, this.mark);

  final String value;
  final String? detail, mark;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return AnimatedSwitcher(
      duration: Motion.base,
      transitionBuilder: plainFade,
      layoutBuilder: (now, before) =>
          Stack(alignment: Alignment.topLeft, children: [...before, ?now]),
      child: Column(
        key: ValueKey((value, detail, mark)),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 9,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SnugText(
                value,
                lines: null,
                style: Type.bodyStrong.ink(context).copyWith(height: 1.25),
              ),
              if (mark case final mark?)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_rounded, size: 15, color: c.good),
                    const SizedBox(width: 3),
                    Flexible(child: Text(mark, style: Type.caption.tint(c.good))),
                  ],
                ),
            ],
          ),
          if (detail case final detail?) Text(detail, style: Type.small.soft(context)),
        ],
      ),
    );
  }
}

/// Both years, one above the other, and the months they share.
class _Seasons extends StatelessWidget {
  const _Seasons({required this.a, required this.b, required this.month});

  final Trek a, b;
  final int month;

  @override
  Widget build(BuildContext context) => Reveal(
    builder: (context, t) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(sharedSeason(a, b), style: Type.body.ink(context)),
        for (final (trek, last) in [(a, false), (b, true)])
          Semantics(
            container: true,
            excludeSemantics: true,
            label: '${trek.name}, best ${Format.monthList(trek.bestMonths)}',
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: trek.name,
                      style: Type.smallStrong.ink(context),
                      children: [
                        TextSpan(
                          text: '  ${Format.monthList(trek.bestMonths)}',
                          style: Type.small.soft(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 7),
                  SeasonStrip(
                    best: trek.bestMonths,
                    avoid: trek.avoidMonths,
                    now: month,
                    letters: last,
                    t: t,
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Both treks as stones. Opening one is how a comparison ends.
class _Doors extends StatelessWidget {
  const _Doors({required this.a, required this.b});

  final Trek a, b;

  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = ((box.maxWidth - _gap) / 2).clamp(0.0, 210.0);
      return Row(
        children: [
          for (final (i, trek) in [a, b].indexed) ...[
            if (i > 0) const SizedBox(width: _gap),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: TrekStone(
                key: ValueKey(trek.id),
                trek: trek,
                width: width,
                alive: false,
                note: shutNote(trek)?.text,
                noteTone: Tone.warn,
                canSave: false,
              ),
            ),
          ],
        ],
      );
    },
  );
}
