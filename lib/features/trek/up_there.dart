import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/weather_glyph.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/weather/trek_window.dart';
import '../../data/weather/weather.dart';
import '../../data/weather/weather_provider.dart';
import '../../domain/models/trek.dart';
import 'cramped.dart';
import 'weather_words.dart';

/// What the mountain is like to be on: the weather at the top, the nights, the
/// signal, the water and the height.
class UpThere extends ConsumerWidget {
  const UpThere({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: Space.pageOf(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Up there', padding: EdgeInsets.only(top: 38, bottom: 12)),
        _WeatherNow(trek: trek),
        const SizedBox(height: 12),
        RowGroup(
          children: [
            if (trek.safetyNote.isNotEmpty)
              TrailRow(
                icon: Icons.warning_amber_rounded,
                title: 'Take care here',
                detail: ref.heightsIn(trek.safetyNote),
              ),
            if (trek.amsRisk != AmsRisk.none)
              TrailRow(
                icon: Icons.monitor_heart_outlined,
                title: 'Altitude sickness: ${trek.amsRisk.label.toLowerCase()} risk',
                detail: 'On the usual itinerary. See the signs and score how you feel.',
                onTap: () => context.push(Routes.altitudeCheck),
              ),
            TrailRow(
              icon: Icons.bedtime_outlined,
              title: 'Nights around ${Format.celsius(trek.nightTempC)}',
              detail: 'A typical night, taken over the whole season',
            ),
            TrailRow(
              icon: Icons.auto_awesome_outlined,
              title: 'The night sky',
              detail:
                  'The stars ${hasCamp(trek) ? 'over the camp' : 'from up there'}, and how dark the moon leaves it',
              onTap: () => context.push(Routes.sky(trek.id)),
            ),
            if (trek.signal.isNotEmpty)
              TrailRow(
                icon: Icons.signal_cellular_alt_rounded,
                title: 'Phone signal',
                detail: ref.heightsIn(trek.signal),
              ),
            if (trek.water.isNotEmpty)
              TrailRow(
                icon: Icons.water_drop_outlined,
                title: 'Water',
                detail: ref.heightsIn(trek.water),
              ),
          ],
        ),
      ],
    ),
  );
}

/// The weather at the high point in one line, and the way to all of it.
class _WeatherNow extends ConsumerWidget {
  const _WeatherNow({required this.trek});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(weatherProvider(trek.id)).value;
    return Panel(
      onTap: () => context.push(Routes.weather(trek.id)),
      child: GlyphAndWords(
        glyph: SizedBox.square(
          dimension: 52,
          child: report == null
              ? null
              : WeatherGlyph(
                  report.isLive ? report.now.kind : report.today.kind,
                  size: 52,
                  night: report.isLive && !report.now.isDay,
                ),
        ),
        words: [
          Text(
            report == null ? 'The weather at the top' : _now(report),
            style: Type.heading.ink(context),
          ),
          const SizedBox(height: 3),
          Text(
            report == null ? 'Asking for it' : _detail(report, ref.read(clockProvider)()),
            style: Type.small.soft(context),
          ),
          if (report != null) ...[
            const SizedBox(height: 3),
            Text(weatherSource(report, ref.read(clockProvider)()), style: Type.small.soft(context)),
          ],
        ],
      ),
    );
  }

  String _now(WeatherReport report) {
    if (!report.isLive) return nightAndDay(report.today);
    return '${Format.degrees(report.now.tempC)}, ${report.now.kind.label.toLowerCase()} now';
  }

  String _detail(WeatherReport report, DateTime now) {
    final window = trekWindow(report, trek, on: report.currentDay(now));
    final why = window.reasons.firstOrNull;
    return [if (report.isLive) 'At ${trek.high.name}.', ?why].join(' ');
  }
}
