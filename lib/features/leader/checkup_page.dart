import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/glide.dart';
import '../../core/motion/grow.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'check_draft.dart';
import 'health_rounds.dart';
import 'look_again.dart';
import 'reading_stone.dart';
import 'symptom_grid.dart';

/// One person of the round: two stones to set, four questions to ask, and if it
/// comes to that, why to look again.
class CheckupPage extends ConsumerStatefulWidget {
  const CheckupPage({
    required this.one,
    required this.draft,
    required this.measuring,
    required this.altitudeM,
    required this.height,
    required this.counts,
    required this.now,
    required this.others,
    required this.onChanged,
    required this.onAgain,
    required this.onRaise,
    super.key,
  });

  final Checkup one;
  final CheckDraft draft;

  /// False when this round already has their numbers and they are only shown.
  final bool measuring;
  final int altitudeM;

  /// Where the round is being held, with the way to change it.
  final Widget height;

  /// Whether the four answers can be called altitude sickness yet.
  final bool counts;
  final DateTime now;

  /// Every check on this batch, to compare this one with.
  final List<HealthReading> others;

  /// Hands on what to change rather than the changed draft: two thumbs can push
  /// two stones in the same frame.
  final ValueChanged<CheckDraft Function(CheckDraft draft)> onChanged;
  final VoidCallback onAgain;
  final VoidCallback onRaise;

  @override
  ConsumerState<CheckupPage> createState() => CheckupPageState();
}

class CheckupPageState extends ConsumerState<CheckupPage> {
  final _scroll = ScrollController();
  final _stones = GlobalKey(), _questions = GlobalKey(), _flag = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Brings whatever is still missing into view.
  void showMissing() {
    final draft = widget.draft;
    if (draft.spo2 != null && draft.pulse != null) {
      _to(_questions);
    } else {
      // Only as far as it takes: the name stays in view where there is room.
      _to(_stones, ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      _to(_stones, ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    }
  }

  void showFlag() => WidgetsBinding.instance.addPostFrameCallback((_) => _to(_flag));

  void _to(
    GlobalKey key, [
    ScrollPositionAlignmentPolicy policy = ScrollPositionAlignmentPolicy.explicit,
  ]) {
    final target = key.currentContext;
    if (!mounted || target == null) return;
    glideIntoView(target, policy: policy);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final person = widget.one.person, draft = widget.draft;
    final first = person.name.split(' ').first;
    // Measured again, the numbers stand beside the ones from a moment ago.
    final last = widget.measuring ? widget.one.now ?? widget.one.before : widget.one.before;
    final saved = widget.measuring ? null : widget.one.now;
    final spo2 = saved?.spo2 ?? draft.spo2, pulse = saved?.pulse ?? draft.pulse;
    final score = saved?.score;
    final reading =
        saved ??
        draft.preview(person, altitudeM: widget.altitudeM, at: widget.now, others: widget.others);
    final worry = last != null && last.needsAttention;

    bool asks(int value, {required bool oxygen}) {
      final tried = (oxygen ? CheckDraft(spo2: value) : CheckDraft(pulse: value)).preview(
        person,
        altitudeM: saved?.altitudeM ?? widget.altitudeM,
        at: widget.now,
        others: widget.others,
      );
      return tried.needsAttention;
    }

    Widget stone(Gauge gauge, int? value, int? before, ValueChanged<int> set) => Expanded(
      child: ReadingStone(
        key: ValueKey('${gauge.name} ${widget.measuring}'),
        gauge: gauge,
        value: value,
        last: before,
        lastSaid: before == null ? null : '$before${gauge.unit} ${_when(last!.at)}',
        onChanged: widget.measuring ? set : null,
      ),
    );

    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(Space.gutter, 10, Space.gutter, 28),
      children: [
        Semantics(header: true, child: SnugText(person.name, style: Type.display.ink(context))),
        const SizedBox(height: 4),
        Text(
          [
            '${person.age}',
            if ((person.bloodGroup ?? '').isNotEmpty) person.bloodGroup!,
            if (last == null) 'never measured on this trek',
          ].join(', '),
          style: Type.body.soft(context),
        ),
        if (worry)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.flag_rounded, size: 18, color: c.danger),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Flagged ${Format.ago(last.at, widget.now)}: ${flagsInShort(last)}.'
                    '${last.note.isEmpty ? '' : ' ${last.note}'}',
                    style: Type.small.ink(context),
                  ),
                ),
              ],
            ),
          ),
        widget.height,
        const SizedBox(height: 8),
        Row(
          key: _stones,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            stone(
              Gauge.oxygen(asks: (value) => asks(value, oxygen: true)),
              spo2,
              last?.spo2,
              (value) => widget.onChanged((draft) => draft.copyWith(spo2: value)),
            ),
            const SizedBox(width: 14),
            stone(
              Gauge.pulse(asks: (value) => asks(value, oxygen: false)),
              pulse,
              last?.pulse,
              (value) => widget.onChanged((draft) => draft.copyWith(pulse: value)),
            ),
          ],
        ),
        SizedBox(key: _questions, height: 24),
        Semantics(
          header: true,
          child: Text('How does $first feel?', style: Type.title.ink(context)),
        ),
        const SizedBox(height: 12),
        SymptomGrid(
          answers: saved != null
              ? {
                  if (score != null)
                    for (final symptom in Symptom.values) symptom: symptom.of(score),
                }
              : draft.answers,
          onChanged: widget.measuring
              ? (answers) => widget.onChanged(
                  (draft) => draft.copyWith(answers: {...draft.answers, ...answers}),
                )
              : null,
        ),
        Grow(
          key: _flag,
          child: reading.needsAttention
              ? LookAgain(
                  reading: reading,
                  firstName: first,
                  scoreCounts: widget.counts,
                  onRaise: widget.onRaise,
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 16),
        if (widget.measuring)
          Entry(
            label: 'Anything else',
            hint: 'Ate little, slept badly',
            initial: draft.note,
            lines: 2,
            maxLength: 200,
            onChanged: (text) => widget.onChanged((draft) => draft.copyWith(note: text)),
          )
        else if (saved != null) ...[
          if (saved.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(saved.note, style: Type.body.ink(context)),
            ),
          QuietButton(
            label: 'Measure again',
            icon: Icons.refresh_rounded,
            expand: true,
            onPressed: () {
              widget.onAgain();
              _to(_stones, ScrollPositionAlignmentPolicy.keepVisibleAtStart);
            },
          ),
        ],
      ],
    );
  }

  String _when(DateTime at) {
    if (at.isSameDay(widget.now)) return 'at ${Format.time(at)}';
    return at.isSameDay(widget.now.dateOnly.plusDays(-1))
        ? (at.hour >= HealthRound.evening ? 'last evening' : 'yesterday')
        : Format.day(at);
  }
}
