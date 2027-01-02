import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/store/studio_draft.dart';
import '../../domain/domain.dart';
import 'studio_check.dart';
import 'studio_facts.dart';
import 'studio_parts.dart';

/// How hard, how high, who may go and what goes wrong.
class SafetyStep extends ConsumerWidget {
  const SafetyStep({required this.draft, required this.change, super.key});

  final StudioDraft draft;
  final Change change;

  static const _access = {
    Access.open: 'Anyone may walk it at any time.',
    Access.seasonal: 'Open for part of the year, shut by snow or by the forest office.',
    Access.permitOnly: 'Nobody gets past the check post without a paper.',
    Access.restricted: 'Partly shut, or open only on conditions.',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Ask(
          'How hard is it?',
          top: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Chips<Difficulty>(
                options: Difficulty.values,
                label: (difficulty) => difficulty.label,
                isPicked: (difficulty) => difficulty == draft.difficulty,
                onTap: (difficulty) => change((d) => d.copyWith(difficulty: difficulty)),
              ),
              const SizedBox(height: 14),
              Peaks(
                level: draft.difficulty.index + 1,
                height: 30,
                label: draft.difficulty.label,
                color: context.palette.ink,
              ),
              const SizedBox(height: 6),
              MergeSemantics(
                child: TrailRow(
                  title: 'Fit for a first trek, with a guide',
                  detail: 'Members will always read both halves of that.',
                  trailing: Switch(
                    value: draft.beginnerFriendly,
                    onChanged: (v) => change((d) => d.copyWith(beginnerFriendly: v)),
                  ),
                  onTap: () => change((d) => d.copyWith(beginnerFriendly: !d.beginnerFriendly)),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 18),
          child: _AltitudeRisk(draft: draft, altitude: ref.altitude),
        ),
        Ask(
          'May people go?',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Chips<Access>(
                options: _access.keys,
                label: (access) => access.label,
                isPicked: (access) => access == draft.access,
                onTap: (access) => change((d) => d.copyWith(access: access)),
              ),
              const SizedBox(height: 9),
              Text(_access[draft.access] ?? '', style: Type.small.soft(context)),
              if (draft.access != Access.open) ...[
                const SizedBox(height: 16),
                Entry(
                  key: const ValueKey('access note'),
                  label: 'What is the rule?',
                  help: 'Who decides, when it changes, and where to ask.',
                  initial: draft.accessNote,
                  lines: 2,
                  onChanged: (v) => change((d) => d.copyWith(accessNote: v)),
                ),
              ],
            ],
          ),
        ),
        Ask(
          'Permits',
          why: draft.permits.isEmpty ? 'Papers people need at the gate.' : null,
          child: _Permits(permits: draft.permits, change: change),
        ),
        Ask(
          'What goes wrong here?',
          why: 'The one thing you tell every group on the first evening.',
          child: Semantics(
            label: 'What goes wrong here?',
            child: Entry(
              label: '',
              hint: 'The stream by the second camp rises after noon. Cross it before ten.',
              initial: draft.safetyNote,
              lines: 3,
              onChanged: (v) => change((d) => d.copyWith(safetyNote: v)),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Entry(
          label: 'Water on the way',
          initial: draft.water,
          onChanged: (v) => change((d) => d.copyWith(water: v)),
        ),
        const SizedBox(height: 16),
        Entry(
          label: 'Phone signal',
          help: 'Where the last bars are, and on which network.',
          initial: draft.signal,
          onChanged: (v) => change((d) => d.copyWith(signal: v)),
        ),
        Ask(
          'Where do these facts come from?',
          why: 'The admin asks for this first, and members can read it on the page of the trek.',
          child: FactsAsked(draft: draft, change: change),
        ),
      ],
    );
  }
}

/// Nobody types this one in: it follows from the heights.
class _AltitudeRisk extends StatelessWidget {
  const _AltitudeRisk({required this.draft, required this.altitude});

  final StudioDraft draft;
  final String Function(num metres) altitude;

  @override
  Widget build(BuildContext context) {
    final risk = amsRiskOf(draft);
    final steep = steepNights(draft);
    final (tone, icon) = switch (risk) {
      AmsRisk.none => (Tone.plain, Icons.terrain_rounded),
      AmsRisk.low => (Tone.info, Icons.terrain_rounded),
      AmsRisk.moderate => (Tone.warn, Icons.warning_amber_rounded),
      AmsRisk.high => (Tone.danger, Icons.warning_amber_rounded),
    };
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Altitude sickness', style: Type.smallStrong.ink(context)),
          const SizedBox(height: 8),
          Tag(
            draft.highest == null ? 'Not known yet' : 'Risk: ${risk.label.toLowerCase()}',
            tone: draft.highest == null ? Tone.plain : tone,
            icon: icon,
          ),
          const SizedBox(height: 10),
          Text(amsInWords(draft, altitude), style: Type.small.soft(context)),
          for (final (:night, :gainM) in steep) ...[
            const SizedBox(height: 10),
            Text(
              'Night $night is ${altitude(gainM)} higher than the night before.',
              style: Type.smallStrong.tint(context.palette.warn),
            ),
          ],
          if (steep.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${Safety.acclimatise[0].text} ${Safety.acclimatise[2].text}',
              style: Type.small.ink(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _Permits extends StatelessWidget {
  const _Permits({required this.permits, required this.change});

  final List<Permit> permits;
  final Change change;

  Future<void> _edit(BuildContext context, [int? at]) async {
    final permit = await showTrailSheet<Permit>(
      context,
      title: at == null ? 'Add a permit' : 'Change the permit',
      builder: (_) => _PermitForm(at == null ? null : permits[at]),
    );
    if (permit == null) return;
    change(
      (d) => d.copyWith(
        permits: at == null ? [...d.permits, permit] : ([...d.permits]..[at] = permit),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, permit) in permits.indexed)
        TrailRow(
          icon: Icons.badge_outlined,
          title: permit.name,
          detail: permit.where,
          onTap: () => _edit(context, i),
          trailing: RoundAction(
            icon: Icons.close_rounded,
            label: 'Remove ${permit.name}',
            onPressed: () {
              change((d) => d.copyWith(permits: [...d.permits]..removeAt(i)));
              showToast(
                context,
                '${permit.name} is gone.',
                action: 'Undo',
                onAction: undoing(
                  context,
                  (store) => store
                      .read(studioDraftProvider.notifier)
                      .change(
                        (d) => d.copyWith(
                          permits: [...d.permits]..insert(math.min(i, d.permits.length), permit),
                        ),
                      ),
                ),
              );
            },
          ),
        ),
      if (permits.isNotEmpty) const SizedBox(height: 8),
      QuietButton(
        label: permits.isEmpty ? 'Add a permit' : 'Add another',
        icon: Icons.add_rounded,
        expand: true,
        onPressed: () => _edit(context),
      ),
    ],
  );
}

class _PermitForm extends StatefulWidget {
  const _PermitForm(this.permit);

  final Permit? permit;

  @override
  State<_PermitForm> createState() => _PermitFormState();
}

class _PermitFormState extends State<_PermitForm> {
  late String _name = widget.permit?.name ?? '', _where = widget.permit?.where ?? '';
  late String _note = widget.permit?.note ?? '';

  @override
  Widget build(BuildContext context) {
    final ready = _name.trim().isNotEmpty && _where.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entry(
          label: 'What it is called',
          initial: _name,
          onChanged: (v) => setState(() => _name = v),
        ),
        const SizedBox(height: 16),
        Entry(
          label: 'Where people get it',
          initial: _where,
          onChanged: (v) => setState(() => _where = v),
        ),
        const SizedBox(height: 16),
        Entry(
          label: 'What to bring, or who arranges it',
          initial: _note,
          lines: 2,
          onChanged: (v) => _note = v,
        ),
        const SizedBox(height: 20),
        SunButton(
          label: widget.permit == null ? 'Add it' : 'Save it',
          onPressed: ready
              ? () =>
                    Navigator.of(context)
                        .pop(Permit(name: _name.trim(), where: _where.trim(), note: _note.trim()))
              : null,
        ),
      ],
    );
  }
}
