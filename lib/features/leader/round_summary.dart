import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/safety_data.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'health_rounds.dart';
import 'oxygen_line.dart';
import 'protocol_sheet.dart';
import 'protocols.dart';
import 'today_parts.dart';

/// The end of a round: everyone's oxygen side by side, and who to keep an eye
/// on. Far below the others says more than any one number.
class RoundSummary extends ConsumerWidget {
  const RoundSummary({
    required this.batch,
    required this.round,
    required this.now,
    required this.onPick,
    super.key,
  });

  final Batch batch;
  final HealthRound round;
  final DateTime now;

  /// Turns to a person by their place in the round.
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = round.people;
    final measured = [
      for (final one in people)
        if (one.now != null) one,
    ];
    final left = [
      for (final one in people)
        if (one.now == null) one,
    ];
    final watch = [
      for (final one in measured)
        if (one.now!.needsAttention) one,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(Space.gutter, 14, Space.gutter, 28),
      children: [
        Semantics(
          header: true,
          child: Text(
            watch.isNotEmpty
                ? 'Watch ${nameList([for (final one in watch) _first(one)])}'
                : left.isEmpty
                ? 'All ${people.length} are checked'
                : measured.isEmpty
                ? 'Nobody is checked yet'
                : '${measured.length} of ${people.length} are checked',
            style: Type.display.ink(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(_lede(measured, left, watch), style: Type.body.soft(context)),
        if (measured.isNotEmpty) ...[
          const SizedBox(height: 22),
          OxygenLine(people: measured),
          const SizedBox(height: 12),
          Text(Safety.oximeterLimits, style: Type.small.soft(context)),
        ],
        if (watch.isNotEmpty) ...[
          SectionTitle(
            round.isEvening ? 'Look at them again tonight' : 'Look at them again today',
            padding: const EdgeInsets.only(top: 28, bottom: 4),
          ),
          for (final one in watch)
            WatchRow(one: one, now: now, onTap: () => onPick(people.indexOf(one))),
          const SizedBox(height: 10),
          Text(LakeLouise.redFlags, style: Type.bodyStrong.ink(context)),
          const SizedBox(height: 14),
          QuietButton(
            label: 'When to go down',
            icon: Protocol.altitude.icon,
            expand: true,
            onPressed: () => showProtocol(context, Protocol.altitude),
          ),
        ],
        if (left.isNotEmpty) ...[
          const SectionTitle('Still to check'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final one in left)
                PickChip(
                  label: one.person.name,
                  picked: false,
                  onTap: () => onPick(people.indexOf(one)),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _lede(List<Checkup> measured, List<Checkup> left, List<Checkup> watch) => [
    if (measured.isEmpty)
      'Oxygen, pulse and four questions for each. What you save stays, so you can stop and go on '
          'later.'
    else if (watch.isEmpty)
      'Nothing in ${measured.length == 1 ? 'this check' : 'these checks'} asks for a second look. '
          'People can still be unwell: act on how they look and feel.'
    else
      '${Format.plural(watch.length, 'check asks', 'checks ask')} for a second look.',
    if (measured.isNotEmpty && left.isNotEmpty)
      '${Format.plural(left.length, 'person is', 'people are')} still to come.',
  ].join(' ');

  static String _first(Checkup one) => one.person.name.split(' ').first;
}
