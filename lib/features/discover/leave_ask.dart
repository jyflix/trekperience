import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/rolling_number.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/milestone.dart' show StonePaint;
import '../../core/ui/snug_text.dart';
import '../../data/store/settings.dart';
import '../../domain/domain.dart';
import 'day_stones.dart';

/// What someone gives, and what they get for it.
class LeaveAsk extends ConsumerWidget {
  const LeaveAsk({required this.free, required this.leave, required this.onLeave, super.key});

  final List<Break> free;
  final int leave;
  final ValueChanged<int> onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = free.fold(0, (sum, one) => sum + one.length);
    final given = free.fold(0, (sum, one) => sum + one.leave.length);
    final saturdays = ref.watch(settingsProvider.select((s) => s.worksSaturdays));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: SnugText('Long weekends', lines: null, style: Type.display.ink(context)),
        ),
        const SizedBox(height: 8),
        Text(
          'Public holidays that join up with a weekend, and the treks that fit into them.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 22),
        Text('Leave you can take each time', style: Type.label.ink(context)),
        const SizedBox(height: 9),
        Segments<int>(
          options: const {0: 'None', 1: '1 day', 2: '2 days', 3: '3 days'},
          value: leave,
          onChanged: onLeave,
        ),
        const SizedBox(height: 10),
        PickChip(
          label: 'I work on Saturdays',
          picked: saturdays,
          icon: Icons.work_outline_rounded,
          onTap: () => ref
              .read(settingsProvider.notifier)
              .change((settings) => settings.copyWith(worksSaturdays: !saturdays)),
        ),
        const SizedBox(height: 24),
        MergeSemantics(
          child: Wrap(
            spacing: 34,
            runSpacing: 12,
            children: [
              _Sum(days, days == 1 ? 'day off' : 'days off in 12 months'),
              _Sum(given, given == 1 ? 'of them is leave' : 'of them leave'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Key(),
      ],
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.value, this.words);

  final int value;
  final String words;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      RollingNumber(value, from: 0, style: Type.figure(44).ink(context)),
      const SizedBox(height: 3),
      Text(words, style: Type.small.soft(context)),
    ],
  );
}

/// What the caps mean.
class _Key extends StatelessWidget {
  const _Key();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 8,
    children: [
      for (final why in FreeBy.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20,
              height: 15,
              decoration: BoxDecoration(
                color: DayPaint.of(why),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(10),
                  bottom: Radius.circular(2),
                ),
              ),
              child: switch (DayPaint.iconOf(why)) {
                final icon? => Icon(
                  icon,
                  size: 12,
                  color: why == FreeBy.leave ? StonePaint.ink : StonePaint.white,
                ),
                null => null,
              },
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(switch (why) {
                FreeBy.weekend => 'Weekend',
                FreeBy.holiday => 'Holiday',
                FreeBy.leave => 'Leave',
              }, style: Type.smallStrong.soft(context)),
            ),
          ],
        ),
    ],
  );
}
