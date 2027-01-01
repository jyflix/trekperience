import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import 'protocols.dart';

/// Opens [protocol] large enough to read at arm's length. It is all on the
/// phone, so it opens without a signal. In a drill it says first that nobody
/// calls the numbers in it.
Future<void> showProtocol(BuildContext context, Protocol protocol, {bool isDrill = false}) =>
    showTrailSheet<void>(
      context,
      title: protocol.title,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [if (isDrill) const DrillBand(nobodyCalls), ProtocolText(protocol)],
      ),
    );

/// Said above every checked text that tells people to call, while it is only
/// practice.
const nobodyCalls =
    'This is an exercise. The text below is the one for a real emergency: read it out, but nobody '
    'calls 112.';

/// A drill looks and works like the real thing, so it says what it is first.
class DrillBand extends StatelessWidget {
  const DrillBand(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final (wash, ink) = Tone.info.of(context.palette);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Panel(
        color: wash,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(Icons.school_rounded, size: 22, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text, style: Type.smallStrong.copyWith(color: ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The parts of a [Protocol] under each other, with the signs to look for as a
/// list.
class ProtocolText extends StatelessWidget {
  const ProtocolText(this.protocol, {super.key});

  final Protocol protocol;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, part) in protocol.parts.indexed) ...[
        if (i > 0) const SizedBox(height: 22),
        // A single part says under the title what the title says.
        if (protocol.parts.length > 1) ...[
          Semantics(header: true, child: Text(part.title, style: Type.heading.ink(context))),
          const SizedBox(height: 6),
        ],
        for (final point in part.points) BulletLine(point),
        if (part.points.isNotEmpty) const SizedBox(height: 6),
        Text(part.text, style: Type.body.ink(context)),
      ],
    ],
  );
}

/// One thing in a list, with a mark the size of a pebble.
class BulletLine extends StatelessWidget {
  const BulletLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MediaQuery.textScalerOf(context).scale(16) * .5),
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: context.palette.inkSoft, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: Type.body.ink(context))),
      ],
    ),
  );
}
