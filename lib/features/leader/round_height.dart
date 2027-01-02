import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import 'trail_day.dart';

enum HeightFrom { leader, phone, plan }

/// How high the round is held, and a way to set it right. What counts as low
/// oxygen depends on it, so a guess is shown as one.
class RoundHeight extends ConsumerWidget {
  const RoundHeight({
    required this.altitudeM,
    required this.source,
    required this.day,
    required this.onPick,
    this.saved,
    super.key,
  });

  final int altitudeM;
  final HeightFrom source;
  final TrailDay? day;
  final ValueChanged<int> onPick;

  /// The height a saved check was made at. It stays as it was.
  final int? saved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final places = day?.points ?? const <DayPoint>[];
    final canPick = saved == null && places.isNotEmpty;
    final height = ref.altitude(saved ?? altitudeM);
    final text = saved != null
        ? 'Measured at $height'
        : switch (source) {
            HeightFrom.leader => 'At $height',
            HeightFrom.phone => 'At $height by this phone',
            HeightFrom.plan => 'At about $height by the plan',
          };
    final line = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        children: [
          Icon(Icons.terrain_rounded, size: 20, color: c.inkSoft),
          const SizedBox(width: 8),
          Flexible(child: Text(text, style: Type.small.soft(context))),
          if (canPick) ...[
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 20, color: c.inkSoft),
          ],
        ],
      ),
    );
    if (!canPick) return line;
    return Pressable(
      onTap: () => _choose(context, places),
      depth: .015,
      label: '$text. Change',
      child: line,
    );
  }

  // The next round may begin while the sheet is open, with new pages below it,
  // so it does not lean on this one.
  void _choose(BuildContext context, List<DayPoint> places) => showTrailSheet<void>(
    context,
    title: 'Where are you now?',
    builder: (sheet) => Consumer(
      builder: (_, ref, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final place in places)
            TrailRow(
              title: place.name,
              detail: ref.altitude(place.altitudeM),
              selected: place.altitudeM == altitudeM,
              onTap: () {
                onPick(place.altitudeM);
                Navigator.of(sheet).pop();
              },
            ),
        ],
      ),
    ),
  );
}
