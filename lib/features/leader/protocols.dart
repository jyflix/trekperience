import 'package:material_ui/material_ui.dart';

import '../../data/catalog/lessons_data.dart';
import '../../data/catalog/safety_data.dart';
import '../../domain/domain.dart';

/// One heading of a [Protocol], with its text and the things to look for.
typedef ProtocolPart = ({String title, String text, List<String> points});

/// What to do about something, short enough to read with wind in the face.
///
/// Every word comes from the safety texts and lessons that were checked against
/// their sources. Nothing is added here, and there is no medicine in it.
class Protocol {
  const Protocol({
    required this.title,
    required this.icon,
    required this.gist,
    required this.parts,
  });

  final String title;
  final IconData icon;

  /// What it is for, in a few words.
  final String gist;
  final List<ProtocolPart> parts;

  static final altitude = Protocol(
    title: 'Altitude sickness',
    icon: Icons.landscape_outlined,
    gist: 'When to go down, and how fast',
    parts: [
      (title: 'One sign is enough', text: Safety.redFlagRule, points: const []),
      (title: Safety.brain.what, text: Safety.brain.act, points: Safety.brain.signs),
      (title: Safety.lungs.what, text: Safety.lungs.act, points: Safety.lungs.signs),
      (title: 'Test their walk', text: Safety.walkTest, points: const []),
      (title: 'Medicine', text: Safety.medicine, points: const []),
    ],
  );

  static final cold = Protocol(
    title: 'Cold',
    icon: Icons.ac_unit_rounded,
    gist: 'Layers, halts and dry clothes',
    parts: [
      for (final (i, title) in const [
        (3, 'At every halt'),
        (2, 'On the climb'),
        (0, 'What to wear'),
        (1, 'What not to'),
      ])
        (title: title, text: _layering.cards[i], points: const <String>[]),
    ],
  );

  static final lightning = _note(
    Safety.lightning,
    icon: Icons.bolt_rounded,
    gist: 'At the first thunder',
  );

  static final river = _note(
    Safety.river,
    icon: Icons.water_rounded,
    gist: 'How to cross, and when not to',
  );

  static final flood = _note(
    Safety.flood,
    icon: Icons.flood_outlined,
    gist: 'When a stream rises or turns muddy',
  );

  static final avalanche = _note(
    Safety.avalanche,
    icon: Icons.downhill_skiing_rounded,
    gist: 'Which slopes to stay off',
  );

  static final calling = Protocol(
    title: 'Calling for help',
    icon: Icons.campaign_outlined,
    gist: 'With a phone, and without one',
    parts: const [
      (title: 'With a phone', text: Safety.call112, points: []),
      (title: 'Without a signal', text: Safety.distressCall, points: []),
      (title: 'The answer', text: Safety.distressReply, points: []),
      (
        title: 'To a helicopter',
        text: Safety.helicopterDoNotWave,
        points: [Safety.helicopterYes, Safety.helicopterNo],
      ),
    ],
  );

  /// The cards a leader carries, most needed first.
  static final cards = [altitude, cold, lightning, river, flood, avalanche, calling];

  /// What helps with an incident of [kind].
  static List<Protocol> of(IncidentKind kind) => switch (kind) {
    IncidentKind.altitude => [altitude, calling],
    IncidentKind.weather => [lightning, flood, avalanche, cold],
    IncidentKind.sos ||
    IncidentKind.injury ||
    IncidentKind.lost ||
    IncidentKind.other => [calling, cold],
  };

  static Protocol _note(SafetyNote note, {required IconData icon, required String gist}) =>
      Protocol(
        title: note.title,
        icon: icon,
        gist: gist,
        parts: [(title: gist, text: note.text, points: const [])],
      );

  static final _layering = lessons.firstWhere((lesson) => lesson.id == 'layering');
}

extension IncidentLook on IncidentKind {
  IconData get icon => switch (this) {
    IncidentKind.sos => Icons.sos_rounded,
    IncidentKind.altitude => Icons.landscape_rounded,
    IncidentKind.injury => Icons.healing_rounded,
    IncidentKind.lost => Icons.person_search_rounded,
    IncidentKind.weather => Icons.thunderstorm_rounded,
    IncidentKind.other => Icons.report_gmailerrorred_rounded,
  };
}
