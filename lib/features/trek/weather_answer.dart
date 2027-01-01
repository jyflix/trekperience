import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../common/units.dart';
import '../../common/weather_glyph.dart';
import '../../common/weather_verdict.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/settings.dart';
import '../../data/weather/trek_window.dart';
import '../../data/weather/weather.dart';
import '../../domain/dates.dart';
import '../../domain/models/trek.dart';
import 'access_panel.dart';
import 'sun_time.dart';
import 'weather_words.dart';

/// "Will it be good up there?" in two words: where, the answer, and when.
///
/// It keeps its height whatever the day, so that the row of days under it
/// stays where the finger is.
class WeatherAnswer extends ConsumerWidget {
  const WeatherAnswer({
    required this.trek,
    required this.report,
    required this.day,
    required this.time,
    super.key,
  });

  final Trek trek;
  final WeatherReport report;
  final WeatherDay day;
  final SunTime time;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final now = ref.read(clockProvider)();
    final window = trekWindow(report, trek, on: day);
    final (:words, :verdict) = verdictInWords(report, trek, window, day: day);
    final colour = switch (verdict) {
      Verdict.good => c.good,
      Verdict.care => c.warn,
      Verdict.avoid => c.danger,
    };
    // The unit stays with its number.
    final height = ref.altitude(heightOf(report, trek));
    return Padding(
      padding: Space.pageOf(context).copyWith(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SnugText(trek.name, lines: null, style: Type.heading.ink(context)),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: AnimatedSwitcher(
                    duration: Motion.base,
                    switchInCurve: Motion.ascend,
                    transitionBuilder: plainFade,
                    layoutBuilder: (now, before) =>
                        Stack(alignment: Alignment.topLeft, children: [...before, ?now]),
                    child: MediaQuery.withClampedTextScaling(
                      key: ValueKey(words),
                      maxScaleFactor: 1.3,
                      child: Text(words, style: Type.display.tint(colour)),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  report.isLive
                      ? '${dayInWords(day.date, now)} at ${trek.high.name}, $height'
                      : 'A typical ${Format.month(day.date.month)} day ${hasCamp(trek) ? 'at the high camp' : 'at ${trek.high.name}'}, $height',
                  style: Type.small.soft(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // The glyph follows the hour that is being looked at.
          ListenableBuilder(
            listenable: time,
            builder: (_, _) => WeatherGlyph(day.kind, size: 64, night: !time.day.isDay(time.clock)),
          ),
        ],
      ),
    );
  }
}

/// Why it is that answer, how it is this minute, and who says so.
class WeatherReasons extends ConsumerWidget {
  const WeatherReasons({
    required this.trek,
    required this.report,
    required this.day,
    required this.busy,
    required this.onRetry,
    super.key,
  });

  final Trek trek;
  final WeatherReport report;
  final WeatherDay day;

  /// Whether a new forecast has been asked for.
  final bool busy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(clockProvider)();
    final window = trekWindow(report, trek, on: day);
    return Padding(
      padding: Space.pageOf(context).copyWith(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (window.reasons.isEmpty)
            Text('Nothing in the forecast stands out.', style: Type.body.ink(context))
          else
            for (final reason in window.reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(reason, style: Type.body.ink(context)),
              ),
          if (report.isLive && day.date.isSameDay(now)) ...[
            const SizedBox(height: 5),
            Text(_justNow(report.now), style: Type.bodyStrong.ink(context)),
          ],
          const SizedBox(height: 8),
          _Source(report: report, now: now, busy: busy, onRetry: onRetry),
        ],
      ),
    );
  }

  static String _justNow(WeatherNow now) {
    final feels = now.feelsC.round() == now.tempC.round()
        ? ''
        : ', feels like ${Format.degrees(now.feelsC)}';
    return 'Now ${Format.degrees(now.tempC)}$feels. ${now.kind.label}, '
        'wind ${now.windKmh.round()} km/h.';
  }
}

/// The state of the trail in one line, above anything that could sound like
/// "go".
class AccessLine extends StatelessWidget {
  const AccessLine({required this.trek, required this.month, super.key});

  final Trek trek;

  /// 1 to 12.
  final int month;

  @override
  Widget build(BuildContext context) {
    final look = accessLook(trek, month: month);
    final (wash, ink) = look.tone.of(context.palette);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(color: wash, borderRadius: Corners.controlAll),
      child: Row(
        children: [
          Icon(look.icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(accessInShort(trek, month: month), style: Type.smallStrong.tint(ink)),
          ),
        ],
      ),
    );
  }
}

/// Where it comes from, how old it is, and a way to ask again.
class _Source extends ConsumerWidget {
  const _Source({
    required this.report,
    required this.now,
    required this.busy,
    required this.onRetry,
  });

  final WeatherReport report;
  final DateTime now;
  final bool busy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mayAsk = ref.watch(settingsProvider.select((settings) => settings.liveWeather));
    return Wrap(
      spacing: 18,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          [weatherSource(report, now), if (!mayAsk) 'Live weather is off.'].join(' '),
          style: Type.small.soft(context),
        ),
        if (!mayAsk)
          TextAction(label: 'Turn it on', onTap: () => context.push(Routes.settings))
        else if (busy)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              child: Text('Asking', style: Type.label.soft(context)),
            ),
          )
        else
          TextAction(label: report.isLive ? 'Ask again' : 'Try for a forecast', onTap: onRetry),
      ],
    );
  }
}
