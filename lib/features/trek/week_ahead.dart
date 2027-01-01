import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../common/weather_glyph.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/weather/weather.dart';
import '../../domain/models/trek.dart';
import 'cramped.dart';
import 'temperature_bar.dart';
import 'weather_words.dart';

/// The days of a forecast. Picking one brings its weather into the scene.
class WeekAhead extends StatelessWidget {
  const WeekAhead({
    required this.days,
    required this.picked,
    required this.now,
    required this.onPick,
    super.key,
  });

  final List<WeatherDay> days;
  final WeatherDay picked;
  final DateTime now;
  final ValueChanged<WeatherDay> onPick;

  @override
  Widget build(BuildContext context) {
    final scale = (
      days.map((day) => day.minC).reduce(math.min),
      days.map((day) => day.maxC).reduce(math.max),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          days.length == 1 ? 'The day' : 'The next ${_count(days.length)} days',
          padding: Space.pageOf(context).copyWith(top: 34, bottom: 8),
        ),
        for (final day in days)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: Space.sideOf(context) - 12),
            child: _Day(
              day: day,
              name: dayInWords(day.date, now),
              isPicked: day == picked,
              scale: scale,
              onTap: () {
                Haptics.tick();
                onPick(day);
              },
            ),
          ),
      ],
    );
  }

  static String _count(int days) =>
      const ['', '', 'two', 'three', 'four', 'five', 'six', 'seven'].elementAtOrNull(days) ??
      '$days';
}

/// The same days as a row of skies, close under the scene they change.
class DayStrip extends StatelessWidget {
  const DayStrip({
    required this.days,
    required this.picked,
    required this.now,
    required this.onPick,
    super.key,
  });

  final List<WeatherDay> days;
  final WeatherDay picked;
  final DateTime now;
  final ValueChanged<WeatherDay> onPick;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final least = math.max(46.0, scaler.scale(42));
    final side = Space.sideOf(context) - 6;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Row(
          children: [
            for (final day in days)
              _DayTab(
                day: day,
                now: now,
                isPicked: day == picked,
                width: math.max(least, (box.maxWidth - 2 * side) / days.length),
                scaler: scaler,
                onTap: () {
                  Haptics.tick();
                  onPick(day);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _DayTab extends StatelessWidget {
  const _DayTab({
    required this.day,
    required this.now,
    required this.isPicked,
    required this.width,
    required this.scaler,
    required this.onTap,
  });

  final WeatherDay day;
  final DateTime now;
  final bool isPicked;
  final double width;
  final TextScaler scaler;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .06,
      selected: isPicked,
      label: '${dayInWords(day.date, now)}, ${day.kind.label}',
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.base,
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isPicked ? c.surface : c.surface.withValues(alpha: 0),
          borderRadius: Corners.controlAll,
        ),
        child: Column(
          children: [
            Text(
              Format.day(day.date).split(',').first,
              style: isPicked ? Type.smallStrong.ink(context) : Type.small.soft(context),
              textScaler: scaler,
              maxLines: 1,
            ),
            const SizedBox(height: 5),
            WeatherGlyph(day.kind, size: 28, alive: isPicked),
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.name,
    required this.isPicked,
    required this.scale,
    required this.onTap,
  });

  final WeatherDay day;
  final String name;
  final bool isPicked;
  final (double, double) scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final cramped = isCramped(context);
    final title = Text(name, style: Type.bodyStrong.ink(context));
    final figures = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TemperatureBar(minC: day.minC, maxC: day.maxC, scale: scale),
        const SizedBox(height: 5),
        Text('${fallInWords(day)}\n${windInWords(day)}', style: Type.small.soft(context)),
      ],
    );
    final glyph = WeatherGlyph(day.kind, size: 34, alive: isPicked);
    return Pressable(
      onTap: onTap,
      depth: .012,
      selected: isPicked,
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.base,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isPicked ? c.surface : c.surface.withValues(alpha: 0),
          borderRadius: Corners.controlAll,
        ),
        child: cramped
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: title),
                      glyph,
                    ],
                  ),
                  const SizedBox(height: 6),
                  figures,
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 84, child: title),
                  glyph,
                  const SizedBox(width: 12),
                  Expanded(child: figures),
                ],
              ),
      ),
    );
  }
}

/// The same day at the two ends of the climb.
class TopAndBottom extends ConsumerWidget {
  const TopAndBottom({
    required this.trek,
    required this.day,
    required this.atM,
    required this.isLive,
    super.key,
  });

  final Trek trek;
  final WeatherDay day;

  /// The height [day] is for.
  final int atM;
  final bool isLive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final base = trek.base;
    if ((atM - base.altitudeM).abs() < 150) return const SizedBox.shrink();
    double below(double tempC) => tempAtHeight(tempC, fromM: atM, toM: base.altitudeM);
    final ends = [
      (
        isLive
            ? trek.high.name
            : hasCamp(trek)
            ? 'The high camp'
            : trek.high.name,
        atM,
        day.minC,
        day.maxC,
      ),
      (base.name, base.altitudeM, below(day.minC), below(day.maxC)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final scale = (
      ends.map((end) => end.$3).reduce(math.min),
      ends.map((end) => end.$4).reduce(math.max),
    );
    return Padding(
      padding: Space.pageOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            'The top and the trailhead',
            padding: EdgeInsets.only(top: 34, bottom: 4),
          ),
          for (final (name, height, low, high) in ends)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(
                    TextSpan(
                      text: name,
                      children: [
                        TextSpan(
                          text: '   ${ref.altitude(height)}',
                          style: Type.small.soft(context),
                        ),
                      ],
                    ),
                    style: Type.bodyStrong.ink(context),
                  ),
                  const SizedBox(height: 7),
                  TemperatureBar(minC: low, maxC: high, scale: scale),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'The trailhead is worked out from the height, about 6° for every 1,000 m. '
            'On a still winter night the valley can be the colder place.',
            style: Type.small.soft(context),
          ),
        ],
      ),
    );
  }
}
