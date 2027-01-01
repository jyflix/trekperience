import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../domain/models/trek.dart';
import 'access_panel.dart';
import 'route_profile.dart';
import 'walk_plan.dart';

/// The way between two stones, in numbers.
class RouteStretch extends ConsumerWidget {
  const RouteStretch({required this.plan, required this.km, required this.onStep, super.key});

  final WalkPlan plan;
  final ValueListenable<double> km;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    return ValueListenableBuilder(
      valueListenable: km,
      builder: (context, km, _) {
        final i = stretchAt(plan, km);
        final day = plan.days[plan.dayAt((plan.stops[i].km + plan.stops[i + 1].km) / 2)];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${Format.km(km)} of ${Format.km(plan.km)}, day ${day.plan.day}',
                    style: Type.small.soft(context),
                  ),
                ),
                const SizedBox(width: 10),
                _Arrow(
                  icon: Icons.arrow_back_rounded,
                  label: 'Walk back to the last stone',
                  onTap: km <= 0 ? null : () => onStep(-1),
                ),
                const SizedBox(width: 8),
                _Arrow(
                  icon: Icons.arrow_forward_rounded,
                  label: 'Walk on to the next stone',
                  onTap: km >= plan.km - .001 ? null : () => onStep(1),
                ),
              ],
            ),
            const SizedBox(height: 2),
            AnimatedSwitcher(
              duration: Motion.base,
              switchInCurve: Motion.ascend,
              transitionBuilder: plainFade,
              layoutBuilder: (now, before) => Stack(
                alignment: Alignment.topLeft,
                children: [
                  // Room for the longest names of this trek, so that the map
                  // does not jump from stone to stone.
                  Visibility(
                    visible: false,
                    maintainSize: true,
                    maintainState: true,
                    maintainAnimation: true,
                    child: _Words(plan: plan, stretch: _longest, feet: feet),
                  ),
                  ...before,
                  ?now,
                ],
              ),
              child: _Words(key: ValueKey(i), plan: plan, stretch: i, feet: feet),
            ),
          ],
        );
      },
    );
  }

  int get _longest {
    var longest = 0;
    for (var i = 1; i < plan.stops.length - 1; i++) {
      if (_Words.names(plan, i).length > _Words.names(plan, longest).length) longest = i;
    }
    return longest;
  }
}

/// Pale when there is nowhere further to go.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: onTap == null ? .4 : 1,
    duration: Motion.quick,
    child: RoundAction(icon: icon, label: label, onPressed: onTap),
  );
}

class _Words extends StatelessWidget {
  const _Words({required this.plan, required this.stretch, required this.feet, super.key});

  final WalkPlan plan;
  final int stretch;
  final bool feet;

  static String names(WalkPlan plan, int stretch) =>
      '${plan.stops[stretch].name} to ${plan.stops[stretch + 1].name}';

  @override
  Widget build(BuildContext context) {
    final from = plan.stops[stretch], to = plan.stops[stretch + 1];
    final climb = to.altitudeM - from.altitudeM;
    final parts = [
      (Format.km(to.km - from.km), null),
      if (climb != 0) (Format.altitude(climb.abs(), feet: feet), climb > 0 ? 'up' : 'down'),
      (_roughly(plan.timeBetween(from.km, to.km)), 'about'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SnugText(names(plan, stretch), lines: null, style: Type.heading.ink(context)),
        const SizedBox(height: 9),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final (value, word) in parts)
              Text.rich(
                TextSpan(
                  children: [
                    if (word == 'about') TextSpan(text: 'about ', style: Type.small.soft(context)),
                    TextSpan(text: value),
                    if (word != null && word != 'about')
                      TextSpan(text: ' $word', style: Type.small.soft(context)),
                  ],
                ),
                style: Type.figure(19, weight: 640).ink(context),
              ),
          ],
        ),
      ],
    );
  }

  /// To the nearest ten minutes, or five on a short stretch: it is an estimate
  /// and should not look like a timetable.
  static String _roughly(Duration time) {
    final step = time.inMinutes < 40 ? 5 : 10;
    final minutes = (time.inMinutes / step).round() * step;
    return Format.duration(Duration(minutes: minutes == 0 ? step : minutes));
  }
}

/// Where the real place is, and what someone has to know before they trust a
/// drawing of it.
class RouteNote extends StatelessWidget {
  const RouteNote({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 4),
      TextAction(
        label: 'Trailhead in maps',
        icon: Icons.north_east_rounded,
        onTap: () => Outside.map(context, trek.base.lat, trek.base.lng, trek.base.name),
      ),
      Text(
        'The places, distances and heights are real. The bends and the land around them are '
        'drawn. Times are estimates for a steady walk.',
        style: Type.small.soft(context),
      ),
    ],
  );
}
