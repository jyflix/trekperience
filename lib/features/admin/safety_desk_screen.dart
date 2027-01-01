import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import 'desk_data.dart';
import 'desk_map.dart';
import 'desk_rows.dart';
import 'flag_band.dart';
import 'flag_words.dart';
import 'state_helplines.dart';
import 'trail_cards.dart';

/// Who needs help, where, and for how long already.
///
/// The open incidents are lights on the map of India and the same ones are
/// lines below it, the oldest without an answer first.
class SafetyDeskScreen extends ConsumerWidget {
  const SafetyDeskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final open = ref.watch(deskIncidentsProvider);
    final last = ref.watch(lastIncidentProvider);
    final out = ref.watch(trailBatchesProvider);
    final closed = [
      for (final incident in ref.watch(visibleIncidentsProvider))
        if (!incident.isOpen) incident,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final (verdict, detail) = deskVerdict(open, last, now);
    return TabPage(
      title: verdict,
      lede: open.isEmpty ? null : detail,
      children: [
        const FlagBands(only: [PlatformFlag.drill]),
        DeskMap(open, last: last),
        if (open.isNotEmpty) ...[const SizedBox(height: 18), DeskRows(open)],
        const SectionTitle('On the trail'),
        if (out.isEmpty)
          Text('No batch is out today.', style: Type.body.soft(context))
        else
          for (final trail in out)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TrailCard(trail, key: ValueKey(trail.batch.id)),
            ),
        const SectionTitle('Helplines', padding: EdgeInsets.only(top: 18, bottom: 12)),
        const StateHelplines(),
        if (closed.isNotEmpty) ...[
          const SectionTitle('Closed lately'),
          ClosedRows(closed.take(5).toList()),
        ],
      ],
    );
  }
}
