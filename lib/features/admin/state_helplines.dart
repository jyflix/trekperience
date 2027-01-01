import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/helplines_data.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'desk_data.dart';

/// Who to call where something is happening.
///
/// The states with an open incident come first, then the ones with a batch
/// out. Any other is one more tap away.
class StateHelplines extends ConsumerStatefulWidget {
  const StateHelplines({super.key});

  @override
  ConsumerState<StateHelplines> createState() => _StateHelplinesState();
}

class _StateHelplinesState extends ConsumerState<StateHelplines> {
  /// What the admin picked. Until then it follows the most pressing incident.
  String? _picked;

  static final List<String> _all = {for (final line in helplines) ...line.states}.toList()..sort();

  /// States that matter right now, with the district to ask for first.
  Map<String, String> _near() {
    final treks = [
      for (final incident in ref.watch(deskIncidentsProvider))
        if (incident.trekId case final id?) ?ref.watch(trekByIdProvider(id)),
      for (final trail in ref.watch(trailBatchesProvider)) trail.trek,
    ];
    final near = <String, String>{};
    for (final trek in treks) {
      if (_all.contains(trek.state)) near.putIfAbsent(trek.state, () => trek.district);
    }
    return near;
  }

  Future<void> _other() async {
    final state = await showTrailSheet<String>(
      context,
      title: 'Helplines by state',
      builder: (context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final state in _all)
            PickChip(
              label: state,
              picked: state == _picked,
              onTap: () => Navigator.pop(context, state),
            ),
        ],
      ),
    );
    if (state != null && mounted) setState(() => _picked = state);
  }

  @override
  Widget build(BuildContext context) {
    final near = _near();
    final state = _picked ?? near.keys.firstOrNull;
    final chips = {...near.keys, ?state};
    final lines = [
      if (state == null)
        ...helplines.where((line) => line.states.isEmpty).take(3)
      else
        ...helplinesFor(helplines, state, district: near[state]).take(4),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in chips)
              PickChip(
                label: name,
                picked: name == state,
                onTap: () => setState(() => _picked = name),
              ),
            PickChip(
              label: chips.isEmpty ? 'Pick a state' : 'Another state',
              icon: Icons.map_outlined,
              picked: false,
              onTap: _other,
            ),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: Motion.base,
          transitionBuilder: plainFade,
          child: RowGroup(
            key: ValueKey(state),
            children: [
              for (final line in lines) _LineRow(line),
              TrailRow(
                title: 'Every number',
                detail: 'Checked on ${Format.date(DateTime.parse(helplinesCheckedOn))}',
                icon: Icons.list_rounded,
                onTap: () => context.push(Routes.helplines),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A helpline: who it reaches, and every number it has as a button.
class _LineRow extends StatelessWidget {
  const _LineRow(this.line);

  final Helpline line;

  @override
  Widget build(BuildContext context) {
    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(line.name, style: Type.bodyStrong.copyWith(color: context.palette.ink, height: 1.25)),
        if (line.detail.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(line.detail, style: Type.small.soft(context)),
        ],
      ],
    );
    final buttons = [
      for (final number in line.numbers)
        Semantics(
          label: 'Call ${line.name} on $number',
          button: true,
          excludeSemantics: true,
          onTap: () => Outside.call(context, number),
          child: QuietButton(
            label: number,
            icon: Icons.call_outlined,
            onPressed: () => Outside.call(context, number),
          ),
        ),
    ];
    // The short ones everybody dials fit beside their name.
    final short =
        line.numbers.length == 1 &&
        line.number.length <= 4 &&
        MediaQuery.textScalerOf(context).scale(1) < 1.3;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: short
          ? Row(
              children: [
                Expanded(child: who),
                const SizedBox(width: 12),
                buttons.single,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                who,
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: buttons),
              ],
            ),
    );
  }
}
