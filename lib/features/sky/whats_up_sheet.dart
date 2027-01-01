import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/sky/sights.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/turn.dart';
import '../../domain/sky/words.dart';
import 'sky_map.dart';

/// What somebody chose in the sheet.
sealed class SkyChoice {
  const SkyChoice();
}

/// Turn to this, at this hour when it is not up yet.
class LookAt extends SkyChoice {
  const LookAt(this.sight, [this.at]);

  final Sight sight;
  final DateTime? at;
}

/// Show the sky of this night.
class ChangeNight extends SkyChoice {
  const ChangeNight(this.evening);

  final DateTime evening;
}

/// Lists in words what the sky shows. It is also the whole screen for somebody
/// who cannot see the drawing.
Future<SkyChoice?> showWhatsUp(
  BuildContext context, {
  required SkyMoment sky,
  required SkyNight night,
  DateTime? nightOut,
}) => showTrailSheet<SkyChoice>(
  context,
  title: 'What is up at ${Format.time(sky.clock)}',
  tall: true,
  builder: (context) => _WhatsUp(sky: sky, night: night, nightOut: nightOut),
);

class _WhatsUp extends StatelessWidget {
  const _WhatsUp({required this.sky, required this.night, required this.nightOut});

  final SkyMoment sky;
  final SkyNight night;
  final DateTime? nightOut;

  @override
  Widget build(BuildContext context) {
    final up = skyGuide.up(sky);
    final coming = skyGuide.later(sky, night);
    // Six are plenty. Keep the best of them, in the order they come.
    final best = ([...coming]..sort((a, b) => b.sight.worth.compareTo(a.sight.worth))).take(6);
    final later = coming.where(best.toSet().contains).toList();
    final out = nightOut;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${skyGuide.moonWords(sky, night, Format.time)} This is the sky without clouds: the app '
          'does not know the weather overhead.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 12),
        if (up.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Nothing with a name yet. It is still too light.',
              style: Type.bodyStrong.ink(context),
            ),
          ),
        for (final (:sight, :way) in up)
          _SightRow(
            sight: sight,
            where: '${whereWords(way)}.',
            onTap: () => Navigator.of(context).pop(LookAt(sight)),
          ),
        if (later.isNotEmpty) ...[
          const SizedBox(height: 20),
          const SectionTitle('Later this night'),
          for (final (:sight, :way, :at) in later)
            _SightRow(
              sight: sight,
              where: 'From ${Format.time(at)}, in the ${directionOf(way.azimuth)}.',
              onTap: () => Navigator.of(context).pop(LookAt(sight, at)),
            ),
        ],
        if (out != null) ...[
          const SizedBox(height: 20),
          const SectionTitle('Your trek'),
          TrailRow(
            title: 'The sky on your first night out',
            detail: Format.day(out),
            icon: Icons.nights_stay_outlined,
            onTap: () => Navigator.of(context).pop(ChangeNight(out)),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'The ridge in the picture is drawn, not surveyed. Real mountains hide more of the low sky.',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}

class _SightRow extends StatelessWidget {
  const _SightRow({required this.sight, required this.where, required this.onTap});

  final Sight sight;
  final String where;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: '${sight.name}, ${sight.western}. $where',
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.palette.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text.rich(
                  TextSpan(
                    text: sight.name,
                    style: Type.heading.ink(context),
                    children: [
                      TextSpan(text: '  ${sight.western}', style: Type.small.soft(context)),
                    ],
                  ),
                ),
                const SizedBox(height: 1),
                Text(where, style: Type.small.soft(context)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(Icons.arrow_outward_rounded, size: 19, color: context.palette.inkFaint),
        ],
      ),
    ),
  );
}
