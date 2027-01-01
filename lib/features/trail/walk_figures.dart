import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../domain/domain.dart';
import 'trail_plan.dart';

const _roll = Duration(milliseconds: 260);

/// Where you are, in numbers that can be read at arm's length in the sun: the
/// height first, then what it took.
class WalkFigures extends ConsumerWidget {
  const WalkFigures({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(
      myLiveTrekProvider.select(
        (l) => (
          up: l.altitudeM,
          km: (l.km * 100).round() / 100,
          climb: l.ascentM,
          time: l.elapsed,
          simulated: l.simulated,
        ),
      ),
    );
    final feet = ref.feet;
    final unit = feet ? ' ft' : ' m';
    final c = context.palette;
    final clock = Format.clock(live.time);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 16,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: RollingNumber(
                    Format.altitudeValue(live.up, feet: feet),
                    style: Type.figure(86, weight: 700).copyWith(color: c.ink),
                    suffix: unit,
                    suffixStyle: Type.figure(34, weight: 560).copyWith(color: c.inkSoft),
                    semanticsLabel: 'Height ${Format.altitude(live.up, feet: feet)}',
                    duration: _roll,
                  ),
                ),
              ),
              if (live.simulated)
                const Padding(padding: EdgeInsets.only(bottom: 14), child: Tag('Simulated')),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 30,
          runSpacing: 14,
          children: [
            _Small(
              label: 'walked',
              child: RollingNumber(
                live.km,
                decimals: 1,
                style: _small.copyWith(color: c.ink),
                suffix: ' km',
                suffixStyle: _unit.copyWith(color: c.inkSoft),
                duration: _roll,
              ),
            ),
            _Small(
              label: 'climbed',
              child: RollingNumber(
                Format.altitudeValue(live.climb, feet: feet),
                style: _small.copyWith(color: c.ink),
                suffix: unit,
                suffixStyle: _unit.copyWith(color: c.inkSoft),
                duration: _roll,
              ),
            ),
            _Small(
              label: 'on foot',
              child: Text(
                // Seconds show that a real walk is being recorded. In a
                // simulated one they would only flicker.
                live.simulated ? clock.substring(0, 5) : clock,
                semanticsLabel: Format.duration(live.time),
                style: _small.copyWith(color: c.ink),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static final _small = Type.figure(30);
  static final _unit = Type.figure(18, weight: 560);
}

class _Small extends StatelessWidget {
  const _Small({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        const SizedBox(height: 4),
        Text(label, style: Type.small.soft(context)),
      ],
    ),
  );
}

/// What lies between here and the next place. The stone above gives the
/// distance; this adds the climb and the time.
class WayAhead extends ConsumerWidget {
  const WayAhead({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ahead = ref.watch(
      myLiveTrekProvider.select((live) {
        final next = live.nextOn(trek);
        if (next == null) return null;
        final way = wayTo(trek, live.alongOf(trek), next);
        return (
          name: placeName(next),
          // In steps people can read while they change.
          up: (way.upM / 10).ceil() * 10,
          down: next.altitudeM < live.altitudeM,
          time: roundedSpan(way.time),
        );
      }),
    );
    if (ahead == null) return const SizedBox.shrink();
    final climb = ahead.up > 20
        ? '${ref.altitude(math.max(10, ahead.up))} still to climb'
        : ahead.down
        ? 'Downhill'
        : 'Mostly level';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('On to ${ahead.name}', style: Type.heading.ink(context)),
        const SizedBox(height: 2),
        Text('$climb, about ${Format.duration(ahead.time)}', style: Type.body.soft(context)),
      ],
    );
  }
}
