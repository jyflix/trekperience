import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/incidents.dart';
import '../../domain/domain.dart';
import 'incident_words.dart';
import 'leader_batches.dart';

/// Moves an incident on to [to]. Having seen it takes one tap and no words;
/// answering and closing ask what to tell the person who called. Nothing is
/// closed without a word about how it ended: there is no way back, and the log
/// is all that is left. [picked] are words the page already knows to be true.
Future<void> moveOn(
  BuildContext context,
  WidgetRef ref,
  Incident incident,
  IncidentStatus to, {
  Set<String> picked = const {},
}) async {
  final store = ref.read(incidentsProvider.notifier);
  if (to == IncidentStatus.acknowledged) {
    if (attemptDo(context, () => store.advance(incident.id, to))) Haptics.land();
    return;
  }
  final first = incident.reporterName.split(' ').first;
  final isCaller = ref.read(standingProvider(incident.id)).isCaller;
  final closing = to == IncidentStatus.resolved;
  final words = await _askWords(
    context,
    title: closing ? 'How did it end?' : 'What is being done?',
    why: switch ((isCaller, closing)) {
      (true, false) => 'It goes into the log, where the safety desk and the organiser read it.',
      (true, true) => 'The safety desk and the organiser are told, and it goes into the log.',
      (false, false) => '$first gets this as a notice.',
      (false, true) => '$first is told, and so is everybody else who heard of the call.',
    },
    picks: closing ? endingWords(incident.kind) : answerWords,
    picked: picked,
    action: closing ? 'Close it' : 'Answer the call',
    wordless: !closing,
  );
  if (words == null || !context.mounted) return;
  if (!attemptDo(context, () => store.advance(incident.id, to, words))) return;
  closing ? Haptics.strike() : Haptics.land();
  // Whoever is back with the group need not be looked for in the count either.
  final standing = ref.read(standingProvider(incident.id));
  if (closing && standing.isLeader && words.contains(backWithTheGroup)) {
    countAsFound(ref, incident.batchId!, {
      for (final entry in ref.read(aboutProvider(incident.id))) entry.participant.id,
    });
  }
}

/// Adds to the log without moving anything.
Future<void> writeNote(BuildContext context, WidgetRef ref, Incident incident) async {
  final words = await _askWords(
    context,
    title: 'Add a note',
    why: 'Everyone on this incident can read it.',
    picks: const [],
    action: 'Add the note',
    wordless: false,
  );
  if (words == null || !context.mounted) return;
  if (attemptDo(context, () => ref.read(incidentsProvider.notifier).addNote(incident.id, words))) {
    Haptics.tap();
  }
}

/// Lets the person who called end it. The same question as on the SOS page.
Future<void> askSafe(BuildContext context, WidgetRef ref, Incident incident) async {
  final sure = await showTrailSheet<bool>(
    context,
    title: 'Are you safe now?',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'This closes your call, and the people who saw it are told.',
          style: Type.body.soft(sheet),
        ),
        const SizedBox(height: 20),
        SunButton(label: 'Yes, I am safe', onPressed: () => Navigator.of(sheet).pop(true)),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Not yet',
          expand: true,
          onPressed: () => Navigator.of(sheet).pop(false),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  if (attemptDo(context, () => ref.read(incidentsProvider.notifier).markSafe(incident.id))) {
    Haptics.land();
  }
}

Future<String?> _askWords(
  BuildContext context, {
  required String title,
  required String why,
  required List<String> picks,
  Set<String> picked = const {},
  required String action,
  required bool wordless,
}) => showTrailSheet<String>(
  context,
  title: title,
  builder: (_) =>
      _WordsForm(why: why, picks: picks, picked: picked, action: action, wordless: wordless),
);

/// Sentences to tap with gloves on, and a field for anything else.
class _WordsForm extends StatefulWidget {
  const _WordsForm({
    required this.why,
    required this.picks,
    required this.picked,
    required this.action,
    required this.wordless,
  });

  final String why;
  final List<String> picks;

  /// Those of [picks] that are ticked from the start.
  final Set<String> picked;
  final String action;

  /// Whether it may go without a word.
  final bool wordless;

  @override
  State<_WordsForm> createState() => _WordsFormState();
}

class _WordsFormState extends State<_WordsForm> {
  final _own = TextEditingController();
  late final _picked = {...widget.picked};

  @override
  void initState() {
    super.initState();
    _own.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final own = _own.text.trim();
    final words = [...widget.picks.where(_picked.contains), if (own.isNotEmpty) own].join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.why, style: Type.body.soft(context)),
        const SizedBox(height: 16),
        if (widget.picks.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pick in widget.picks)
                PickChip(
                  label: pick.replaceAll(RegExp(r'\.$'), ''),
                  picked: _picked.contains(pick),
                  onTap: () => setState(
                    () => _picked.contains(pick) ? _picked.remove(pick) : _picked.add(pick),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        Entry(
          label: widget.picks.isEmpty ? 'Note' : 'In your own words',
          controller: _own,
          hint: widget.picks.isEmpty ? 'Drank half a litre, resting now' : null,
          lines: 3,
          maxLength: 300,
        ),
        const SizedBox(height: 18),
        SunButton(
          label: widget.action,
          onPressed: widget.wordless || words.isNotEmpty
              ? () => Navigator.of(context).pop(words)
              : null,
        ),
      ],
    );
  }
}
