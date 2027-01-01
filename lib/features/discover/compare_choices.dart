import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'compare_facts.dart';
import 'trek_status.dart';

/// Nothing to compare yet, or only one: what to put there.
class CompareChoices extends ConsumerWidget {
  const CompareChoices({
    required this.beside,
    required this.saved,
    required this.treks,
    required this.month,
    required this.onPick,
    required this.onBrowse,
    super.key,
  });

  /// The one that is already there.
  final Trek? beside;
  final List<Trek> saved, treks;
  final int month;
  final ValueChanged<Trek> onPick;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final beside = this.beside;
    final kept = [
      for (final trek in saved)
        if (trek.id != beside?.id) trek,
    ];
    final others = [
      for (final trek
          in beside == null
              ? treks.where((trek) => shutNote(trek) == null && trek.isInSeason(month))
              : mostLike(beside, treks))
        if (!kept.contains(trek)) trek,
    ].take(5);
    Widget line(Trek trek) => TrekLine(
      trek: trek,
      detail: ref.statusOf(trek, month),
      trailing: Icon(Icons.add_rounded, color: context.palette.inkSoft, size: 22),
      onTap: () => onPick(trek),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: Ascend.all([
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            beside == null ? 'Which two?' : 'And beside ${beside.name}?',
            style: Type.display.ink(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          beside == null
              ? 'Choose two treks to see them on one scale, and what each asks of you.'
              : 'Choose one more to see them on one scale.',
          style: Type.body.soft(context),
        ),
        if (kept.isNotEmpty) ...[
          const SectionTitle('Saved by you', padding: EdgeInsets.only(top: 26, bottom: 4)),
          for (final trek in kept.take(4)) line(trek),
        ],
        if (others.isNotEmpty) ...[
          SectionTitle(
            beside == null ? 'In season in ${Format.month(month)}' : 'Most like ${beside.name}',
            padding: const EdgeInsets.only(top: 26, bottom: 4),
          ),
          for (final trek in others) line(trek),
        ],
        const SizedBox(height: Space.lg),
        QuietButton(
          label: 'Look through all ${treks.length}',
          icon: Icons.search_rounded,
          expand: true,
          onPressed: onBrowse,
        ),
      ]),
    );
  }
}
