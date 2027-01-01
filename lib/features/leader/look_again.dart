import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/catalog/safety_data.dart';
import '../../domain/domain.dart';
import 'health_rounds.dart';
import 'protocol_sheet.dart';
import 'protocols.dart';

/// Why a check asks for a second look, in words, and what to do next. Shown
/// while the numbers are being set, so nobody has to save them to find out.
class LookAgain extends StatelessWidget {
  const LookAgain({
    required this.reading,
    required this.firstName,
    required this.scoreCounts,
    required this.onRaise,
    super.key,
  });

  final HealthReading reading;
  final String firstName;

  /// False while they have not been at this height for long enough to call the
  /// four answers altitude sickness.
  final bool scoreCounts;
  final VoidCallback onRaise;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final score = reading.score;
    final unwell = score?.isUnwell ?? false;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 26),
          Row(
            children: [
              Icon(Icons.flag_rounded, color: c.danger, size: 26),
              const SizedBox(width: 10),
              Expanded(child: Text('Look at $firstName again', style: Type.title.ink(context))),
            ],
          ),
          const SizedBox(height: 8),
          for (final why in flagsOf(reading, scoreCounts: scoreCounts))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(why, style: Type.body.ink(context)),
            ),
          if (unwell) ...[
            const SizedBox(height: 8),
            // It speaks to the person it is about.
            Text('Read this to $firstName', style: Type.label.ink(context)),
            const SizedBox(height: 4),
            Text(score!.advice, style: Type.body.ink(context)),
            // Too early for a name is not too early to take care.
            if (!scoreCounts && score.hasAms) ...[
              const SizedBox(height: 10),
              Text(Safety.waitBeforeScoring, style: Type.small.soft(context)),
            ],
          ],
          if (reading.oxygenAsks || reading.fastPulse) ...[
            const SizedBox(height: 14),
            Text('Measure once more', style: Type.label.ink(context)),
            const SizedBox(height: 4),
            for (final step in Safety.oximeterSteps.take(4)) BulletLine(step),
          ],
          const SizedBox(height: 14),
          Text(LakeLouise.redFlags, style: Type.bodyStrong.copyWith(color: c.danger)),
          const SizedBox(height: 8),
          Text(Safety.symptomCheckIsNot, style: Type.small.soft(context)),
          const SizedBox(height: 16),
          QuietButton(
            label: 'When to go down',
            icon: Protocol.altitude.icon,
            expand: true,
            onPressed: () => showProtocol(context, Protocol.altitude),
          ),
          const SizedBox(height: 10),
          QuietButton(
            label: 'Raise an incident',
            icon: Icons.emergency_outlined,
            danger: true,
            expand: true,
            onPressed: onRaise,
          ),
        ],
      ),
    );
  }
}
