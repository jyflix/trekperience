import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/fix_words.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/live/position_source.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'leader_batches.dart';
import 'protocols.dart';

/// Raises an incident on [batch] and opens it. [kind], [people] and [note] fill
/// in what the page that asks already knows.
Future<void> raiseIncident(
  BuildContext context, {
  required Batch batch,
  IncidentKind? kind,
  List<Participant> people = const [],
  String note = '',
}) async {
  final raised = await showTrailSheet<Incident>(
    context,
    title: 'Raise an incident',
    tall: true,
    builder: (_) => _RaiseForm(batch: batch, kind: kind, people: people, note: note),
  );
  if (raised != null && context.mounted) await context.push(Routes.incident(raised.id));
}

/// The same for [people] who were not there at the count made [at].
Future<void> raiseLost(
  BuildContext context, {
  required Batch batch,
  required List<Participant> people,
  required DateTime at,
}) => raiseIncident(
  context,
  batch: batch,
  kind: IncidentKind.lost,
  people: people,
  // With the day: it may be raised the morning after, and is read later still.
  note: 'Not at the headcount at ${Format.time(at)} on ${Format.day(at)}.',
);

class _RaiseForm extends ConsumerStatefulWidget {
  const _RaiseForm({
    required this.batch,
    required this.kind,
    required this.people,
    required this.note,
  });

  final Batch batch;
  final IncidentKind? kind;
  final List<Participant> people;
  final String note;

  @override
  ConsumerState<_RaiseForm> createState() => _RaiseFormState();
}

class _RaiseFormState extends ConsumerState<_RaiseForm> {
  late IncidentKind? _kind = widget.kind;
  late Severity? _severity = widget.kind == null ? null : usualSeverity(widget.kind!);

  /// Who it is about: participant to name.
  late final _about = {for (final person in widget.people) person.id: person.name};
  late final _note = TextEditingController(text: widget.note);

  Fix? _found;
  StreamSubscription<Fix>? _eye;
  bool _looking = true;

  /// The best position so far, as long as it can pass for where they are. A form
  /// may lie open for a long time.
  Fix? get _fix {
    final found = _found;
    return found != null && found.isCurrentAt(ref.read(clockProvider)()) ? found : null;
  }

  @override
  void initState() {
    super.initState();
    _find();
  }

  /// Nobody waits for the position: if it is late, the incident goes without.
  Future<void> _find() async {
    final gps = ref.read(positionSourceProvider);
    final fix = await gps.current(ask: true).catchError((Object _) => null);
    if (!mounted) return;
    setState(() {
      _found = fix;
      _looking = false;
    });
    _eye = gps.look().listen(
      (fix) => setState(() => _found = Fix.better(_found, fix, ref.read(clockProvider)())),
      onError: (Object _) {},
    );
  }

  @override
  void dispose() {
    _eye?.cancel();
    _note.dispose();
    super.dispose();
  }

  void _pick(IncidentKind kind) => setState(() {
    _kind = kind;
    _severity = usualSeverity(kind);
  });

  void _raise(int? altitudeM) {
    final text = _note.text.trim(), fix = _fix;
    final who = _about.isEmpty ? '' : nameList(_about.values.toList());
    final raised = attempt(
      context,
      () => ref
          .read(incidentsProvider.notifier)
          .raise(
            kind: _kind!,
            severity: _severity,
            batchId: widget.batch.id,
            lat: fix?.lat,
            lng: fix?.lng,
            positionAt: fix?.at,
            positionWithinM: fix?.accuracyM.ceil(),
            altitudeM: altitudeM,
            aboutIds: _about.keys,
            note: who.isEmpty
                ? text
                : text.isEmpty
                ? who
                : '$who: $text',
          ),
    );
    if (raised == null) return;
    Haptics.strike();
    Navigator.of(context).pop(raised);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final now = ref.watch(clockProvider)();
    final group = ref.watch(groupProvider(widget.batch.id));
    // What the phone measures, and otherwise where the plan puts the group.
    final altitude = _fix?.altitudeM?.round() ?? ref.whereabouts(widget.batch)?.where.altitudeM;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final wide = MediaQuery.textScalerOf(context).scale(1) < 1.3;
            final width = wide ? (box.maxWidth - 10) / 2 : box.maxWidth;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final kind in const [
                  IncidentKind.altitude,
                  IncidentKind.injury,
                  IncidentKind.lost,
                  IncidentKind.weather,
                  IncidentKind.other,
                  IncidentKind.sos,
                ])
                  SizedBox(
                    width: width,
                    child: _KindTile(kind: kind, picked: _kind == kind, onTap: () => _pick(kind)),
                  ),
              ],
            );
          },
        ),
        if (group.isNotEmpty) ...[
          const _Ask('Who is it about?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in group)
                PickChip(
                  label: entry.participant.name,
                  picked: _about.containsKey(entry.participant.id),
                  onTap: () => setState(() {
                    final Participant(:id, :name) = entry.participant;
                    _about.containsKey(id) ? _about.remove(id) : _about[id] = name;
                  }),
                ),
            ],
          ),
        ],
        const _Ask('How bad is it?'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final severity in Severity.values.reversed)
              PickChip(
                label: severity.label,
                picked: _severity == severity,
                onTap: () => setState(() => _severity = severity),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Entry(
          label: 'What happened',
          controller: _note,
          hint: 'Awake? Talking? Walking?',
          lines: 3,
          maxLength: 300,
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              _fix == null ? Icons.location_searching_rounded : Icons.my_location_rounded,
              size: 20,
              color: c.inkSoft,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                [
                  if (_fix case final fix?)
                    'Position ${fix.ago(now) == null ? 'found' : 'from ${fix.ago(now)}'}, '
                        '${fix.within}.'
                  else if (_looking)
                    'Finding your position. You do not have to wait for it.'
                  else
                    'No position. Say in the note where you are.',
                  if (altitude != null)
                    _fix?.altitudeM == null
                        ? 'About ${ref.altitude(altitude)} by the plan.'
                        : '${ref.altitude(altitude)}.',
                ].join(' '),
                style: Type.small.soft(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SunButton(
          label: _kind == null ? 'Choose what it is' : 'Raise it',
          danger: true,
          icon: Icons.emergency_rounded,
          onPressed: _kind == null ? null : () => _raise(altitude),
        ),
        const SizedBox(height: 12),
        Text(
          'This demo tells the safety desk and your organiser on this phone only. In a real '
          'emergency call 112.',
          style: Type.small.soft(context),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(text, style: Type.label.ink(context)),
  );
}

class _KindTile extends StatelessWidget {
  const _KindTile({required this.kind, required this.picked, required this.onTap});

  final IncidentKind kind;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      label: kind.label,
      selected: picked,
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.quick,
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: picked ? c.ink : c.sunken,
          borderRadius: Corners.controlAll,
        ),
        child: Row(
          children: [
            Icon(kind.icon, size: 26, color: picked ? c.ground : c.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                kind == IncidentKind.lost ? 'Lost' : kind.label,
                style: Type.label.copyWith(color: picked ? c.ground : c.ink, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the store picks when nobody says otherwise, shown so that the leader
/// can change it.
Severity usualSeverity(IncidentKind kind) => switch (kind) {
  IncidentKind.sos => Severity.critical,
  IncidentKind.altitude || IncidentKind.injury || IncidentKind.lost => Severity.high,
  IncidentKind.weather => Severity.medium,
  IncidentKind.other => Severity.low,
};
