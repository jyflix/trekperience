import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/heights.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../domain/models/trek.dart';

/// What the trek is called, where it is, and how big it is.
class TrekIntro extends ConsumerWidget {
  const TrekIntro({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final feet = ref.feet;
    final name = MediaQuery.sizeOf(context).width < 360
        ? Type.hero.copyWith(fontSize: 33)
        : Type.hero;
    final km = trek.distanceKm;
    final onFoot = trek.itinerary.where((day) => day.km > 0).length;
    return Padding(
      padding: Space.pageOf(context).copyWith(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: Semantics(
              header: true,
              child: SnugText(trek.name, style: name.ink(context), lines: 3),
            ),
          ),
          const SizedBox(height: 5),
          Text(trek.devanagari, style: Type.hindi(20).tint(c.sunInk)),
          if (trek.status != TrekStatus.live) ...[
            const SizedBox(height: 8),
            Tag(trek.status.label, tone: Tone.info, icon: Icons.visibility_off_outlined),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Small(icon: Icons.place_outlined, text: _place),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(child: Peaks(level: trek.difficulty.index + 1, height: 14)),
                  const SizedBox(width: 6),
                  Text(trek.difficulty.label, style: Type.smallStrong.ink(context)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 28,
            runSpacing: 14,
            children: [
              Figure(
                value: '${trek.days}',
                unit: trek.days == 1 ? 'day' : 'days',
                label: trek.days == 1
                    ? (_comesBack ? 'There and back' : 'One way')
                    : onFoot == 0 || onFoot == trek.days
                    ? 'All on foot'
                    : '$onFoot on foot',
              ),
              Figure(
                value: km == km.roundToDouble() ? '${km.round()}' : km.toStringAsFixed(1),
                unit: 'km',
                label: 'To walk',
              ),
              Figure(
                value: Format.count(Format.altitudeValue(trek.high.altitudeM, feet: feet)),
                unit: feet ? 'ft' : 'm',
                label: trek.high.name,
              ),
            ],
          ),
          const SizedBox(height: 20),
          HeightText(trek.tagline, style: Type.body.ink(context)),
          if (trek.beginnerFriendly && _isOpen) ...[
            const SizedBox(height: 8),
            const _Small(icon: Icons.hiking_rounded, text: 'Fine for a first trek, with a guide'),
          ],
        ],
      ),
    );
  }

  /// Nobody is talked into a trail that says no.
  bool get _isOpen => trek.access != Access.closed && trek.access != Access.restricted;

  /// Whether the walk ends where it began.
  bool get _comesBack {
    final stops = trek.waypoints;
    if (stops.length < 2) return true;
    // A route that stops at the top is walked again the other way.
    if (trek.distanceKm > trek.routeKm * 1.5) return true;
    String place(Waypoint stop) => stop.name.split(RegExp('[ ,]')).first;
    return place(stops.first) == place(stops.last) &&
        (stops.first.altitudeM - stops.last.altitudeM).abs() < 15;
  }

  /// "Chamoli, Uttarakhand". Some districts carry their state in their name.
  String get _place => trek.district.isEmpty || trek.district == trek.state
      ? trek.state
      : '${trek.district}, ${trek.state}';
}

class _Small extends StatelessWidget {
  const _Small({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: context.palette.inkSoft),
      const SizedBox(width: 4),
      Flexible(child: Text(text, style: Type.small.soft(context))),
    ],
  );
}
