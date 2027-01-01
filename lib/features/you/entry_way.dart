import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/theme/type.dart';
import '../../core/ui/elevation_profile.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/settings.dart';
import '../../domain/domain.dart';
import 'walk_line.dart';

/// Writes a height in the unit this person chose, for text that leaves the
/// screen.
final heightWordsProvider = Provider<String Function(int metres)>((ref) {
  final feet = ref.watch(settingsProvider.select((settings) => settings.feet));
  return (metres) => Format.altitude(metres, feet: feet);
});

/// How high, how far, how long. The height first: it is what people ask.
class EntryFigures extends ConsumerWidget {
  const EntryFigures({required this.log, super.key});

  final TrekLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    final unit = feet ? 'ft' : 'm';
    String height(int metres) => Format.count(Format.altitudeValue(metres, feet: feet));
    final hours = log.duration.inMinutes / 60;
    return Wrap(
      spacing: 26,
      runSpacing: 16,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Figure(value: height(log.maxAltitudeM), unit: unit, label: 'highest', size: 44),
        Figure(value: height(log.ascentM), unit: unit, label: 'climbed'),
        Figure(
          value: Format.km(log.distanceKm).replaceAll(' km', ''),
          unit: 'km',
          label: 'on foot',
        ),
        // Without a recording nobody knows.
        if (log.viaLive && hours > 0)
          Figure(
            value: hours < 10 ? hours.toStringAsFixed(1) : '${hours.round()}',
            unit: 'h',
            label: 'walking',
          ),
      ],
    );
  }
}

/// The climb they did, with the places along it.
class EntryWay extends ConsumerWidget {
  const EntryWay({required this.log, required this.trek, super.key});

  final TrekLog log;
  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Switched off again before the first bend: there is no way to show.
    if (log.viaLive && log.trace.length < 2) return const SizedBox.shrink();
    final line = WalkLine.of(log, trek);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('The way'),
        ElevationProfile(points: line.points, feet: ref.feet, height: 200),
        const SizedBox(height: 10),
        Text(
          log.simulated
              ? 'The line of a simulated walk. Run a finger along it to read the heights.'
              : line.isRecorded
              ? 'Recorded by your phone on the way. Run a finger along it to read the heights.'
              : 'The line of the trek itself, as this walk was not recorded. Run a finger along it '
                    'to read the heights.',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}
