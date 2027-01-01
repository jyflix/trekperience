import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/gear_data.dart';
import '../../data/catalog/rules_data.dart';
import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'booking_draft.dart';
import 'date_step.dart';
import 'fare_lines.dart';
import 'refund_slope.dart';
import 'step_frame.dart';
import 'trip_words.dart';

/// Last stop: everything there is to know before paying, and nothing to type.
class PayStep extends ConsumerWidget {
  const PayStep({required this.trek, required this.onStep, this.trouble, super.key});

  final Trek trek;

  /// Goes back to change something.
  final ValueChanged<int> onStep;
  final String? trouble;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(draftBatchProvider(trek.id));
    final people = ref.watch(draftPeopleProvider(trek.id));
    if (batch == null || people.isEmpty) return const SizedBox();
    final draft = ref.watch(bookingDraftProvider(trek.id));
    final lines = fareLines(batch, heads: people.length, extras: draft.extras);
    final total = lines.fold(0, (sum, line) => sum + line.amountInr);
    final steps = refundSteps(start: batch.start, today: ref.watch(todayProvider), totalInr: total);
    final coming = people.any((person) => person.isSelf);
    final clash = coming ? clashIn(ref.watch(busyDaysProvider), batch) : null;
    return StepFrame(
      title: 'Look it over, then pay',
      trouble: trouble,
      children: [
        RowGroup(
          children: [
            _Fact(
              title: '${batch.dates}, ${batch.weekdays}',
              detail:
                  'Meet at ${batch.meetingPoint}, ${batch.reportTime}.'
                  '${clash == null ? '' : '\n${clash.why}, ${Format.range(clash.start, clash.end)}.'}',
              warn: clash != null,
              onChange: () => onStep(0),
            ),
            _Fact(
              title: Format.plural(people.length, 'person', 'people'),
              detail: [for (final person in people) '${person.name}, ${person.age}'].join('\n'),
              onChange: () => onStep(1),
            ),
            _Fact(
              title: draft.extras.isEmpty ? 'No extras' : 'Extras',
              detail: _extras(draft.extras),
              onChange: () => onStep(2),
            ),
          ],
        ),
        const SectionTitle('What it costs'),
        Panel(child: FareList(lines, total: total)),
        const SectionTitle('Pay with'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final way in BookingDraft.payments)
              PickChip(
                label: way,
                picked: draft.paidWith == way,
                onTap: () {
                  Haptics.tap();
                  ref.read(bookingDraftProvider(trek.id).notifier).payWith(way);
                },
              ),
          ],
        ),
        const SectionTitle('If you cancel'),
        if (steps.length > 1) ...[RefundSlope(steps), const SizedBox(height: 14)],
        Text(refundWords(steps), style: Type.body.ink(context)),
        const SectionTitle('By paying you agree'),
        _Agreement(trek: trek, batch: batch),
      ],
    );
  }

  static String? _extras(Extras extras) {
    final names = [
      if (extras.offloading) 'rucksack offloading',
      if (extras.transport) 'shared transport',
      for (final item in gearCatalog)
        if (extras.gearIds.contains(item.id)) gearShortName(item).toLowerCase(),
    ];
    if (names.isEmpty) return null;
    final text = names.join(', ');
    return '${text[0].toUpperCase()}${text.substring(1)}';
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.title,
    required this.detail,
    required this.onChange,
    this.warn = false,
  });

  final String title;
  final String? detail;
  final bool warn;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => TrailRow(
    title: title,
    detail: detail,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (warn) ...[
          Icon(Icons.warning_amber_rounded, size: 20, color: context.palette.warn),
          const SizedBox(width: 8),
        ],
        Text('Change', style: Type.smallStrong.soft(context)),
      ],
    ),
    onTap: onChange,
  );
}

/// What someone signs up to, in plain words, with the small print one tap away.
class _Agreement extends ConsumerWidget {
  const _Agreement({required this.trek, required this.batch});

  final Trek trek;
  final Batch batch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organiser = ref.watch(userByIdProvider(batch.organiserId));
    final who = organiser?.company ?? organiser?.name ?? 'the organiser';
    final rules = rulesFor(trek);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Point('to the refund steps above.'),
        _Point('that $who and your leader see the names, ages and phone numbers you gave.'),
        const _Point('that the leader decides on the trail, and may turn the group around.'),
        if (trek.permits.isNotEmpty)
          _Point(
            'to have the papers this trek needs: '
            '${trek.permits.map((permit) => _lower(permit.name)).join(', ')}.',
            link: 'See the permits',
            onTap: () => context.push(Routes.permits(trek.id)),
          ),
        if (rules.isNotEmpty)
          _Point(
            'to follow the rules of ${trek.state}.',
            link: 'Read ${rules.length == 1 ? 'the rule' : 'all ${rules.length}'}',
            onTap: () => showTrailSheet<void>(
              context,
              title: 'Rules on ${trek.name}',
              builder: (_) => _Rules(rules),
            ),
          ),
      ],
    );
  }

  /// Joins a name into a sentence, but leaves names like KFDC alone.
  static String _lower(String name) =>
      name.length > 1 && name[1] == name[1].toLowerCase() && !name.contains(RegExp('[a-z] [A-Z]'))
      ? '${name[0].toLowerCase()}${name.substring(1)}'
      : name;
}

class _Point extends StatelessWidget {
  const _Point(this.text, {this.link, this.onTap});

  final String text;
  final String? link;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 9, right: 12),
            child: SizedBox.square(
              dimension: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(color: context.palette.inkFaint, shape: BoxShape.circle),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: Type.body.ink(context)),
                if (link case final link?) ...[
                  const SizedBox(height: 3),
                  Text(
                    link,
                    style: Type.smallStrong.copyWith(
                      color: context.palette.ink,
                      decoration: TextDecoration.underline,
                      decorationColor: context.palette.sun,
                      decorationThickness: 2.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return onTap == null
        ? line
        : Pressable(onTap: onTap, depth: .01, focusRadius: Corners.controlAll, child: line);
  }
}

class _Rules extends StatelessWidget {
  const _Rules(this.rules);

  final List<StateRule> rules;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final rule in rules) ...[
        Text(rule.title, style: Type.label.ink(context)),
        const SizedBox(height: 3),
        Text(rule.text, style: Type.body.soft(context)),
        if (rule.url case final url?) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(
              label: 'Open the official page',
              icon: Icons.open_in_new_rounded,
              onPressed: () => Outside.web(context, url),
            ),
          ),
        ],
        const SizedBox(height: 18),
      ],
      Text(
        'Checked on ${Format.date(DateTime.parse(rulesCheckedOn))}. Rules change, so confirm '
        'before you go.',
        style: Type.small.soft(context),
      ),
    ],
  );
}
