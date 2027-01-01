import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/weather/sun_times.dart';
import '../../data/weather/weather.dart';
import '../../data/weather/weather_provider.dart';
import '../../domain/models/trek.dart';
import 'hour_ribbon.dart';
import 'sky_bar.dart';
import 'sun_clock.dart';
import 'sun_time.dart';
import 'trek_detail_screen.dart' show NoSuchTrek;
import 'weather_answer.dart';
import 'weather_words.dart';
import 'week_ahead.dart';

/// Whether it will be good up there, and what it will look like.
class WeatherScreen extends ConsumerWidget {
  const WeatherScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    return trek == null ? const NoSuchTrek() : _WeatherPage(key: ValueKey(trekId), trek: trek);
  }
}

class _WeatherPage extends ConsumerStatefulWidget {
  const _WeatherPage({required this.trek, super.key});

  final Trek trek;

  @override
  ConsumerState<_WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends ConsumerState<_WeatherPage> with TickerProviderStateMixin {
  late final SunTime _time;
  final _scroll = ScrollController();

  /// The day being looked at. Null for today.
  DateTime? _date;
  bool _busy = false;

  Trek get _trek => widget.trek;

  @override
  void initState() {
    super.initState();
    final clock = ref.read(clockProvider);
    _time = SunTime(
      vsync: this,
      day: SunClock.of(_trek, clock()),
      now: () => SunClock.hourOf(clock()),
    );
    // The forecast knows its own sunrise, so the sun follows that one.
    ref.listenManual(weatherProvider(_trek.id), (_, next) {
      if (next.value case final report?) _setSun(_dayOf(report));
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _time.dispose();
    super.dispose();
  }

  WeatherDay _dayOf(WeatherReport report) {
    final date = _date;
    return (date == null ? null : report.dayOn(date)) ??
        report.currentDay(ref.read(clockProvider)());
  }

  void _pick(WeatherDay day) {
    setState(() => _date = day.date);
    _setSun(day);
  }

  /// From the table further down, where the scene is out of sight.
  void _pickAndShow(WeatherDay day) {
    _pick(day);
    _scroll.glideTo(0);
  }

  void _setSun(WeatherDay day) {
    final place = SunTimes.at(_trek.high.lat, _trek.high.lng, day.date);
    _time.day = SunClock(
      SunTimes(
        sunrise: day.sunrise,
        sunset: day.sunset,
        sunriseAzimuth: place.sunriseAzimuth,
        sunsetAzimuth: place.sunsetAzimuth,
      ),
    );
  }

  Future<void> _askAgain() async {
    setState(() => _busy = true);
    WeatherReport? report;
    try {
      report = await ref.refresh(weatherProvider(_trek.id).future);
    } on Object {
      report = null;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    final now = ref.read(clockProvider)();
    if (report == null) {
      showToast(context, 'No answer. Try again when the signal is better.');
    } else if (!report.isLive) {
      showToast(
        context,
        'No forecast came through. This is still the usual ${Format.month(now.month)}.',
      );
    } else if (now.difference(report.fetchedAt) > const Duration(minutes: 1)) {
      showToast(
        context,
        'No answer. This is the forecast from ${Format.ago(report.fetchedAt, now)}.',
      );
    } else {
      Haptics.land();
    }
  }

  @override
  Widget build(BuildContext context) {
    final weather = ref.watch(weatherProvider(_trek.id));
    final today = ref.watch(todayProvider);
    final report = weather.value;
    final day = report == null ? null : _dayOf(report);
    final air = day?.kind.air ?? _trek.scene.air;
    final screen = MediaQuery.sizeOf(context);
    return Scaffold(
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SkyBar(
            trek: _trek,
            time: _time,
            moonPhase: moonPhaseAt(day?.date ?? today),
            // Low enough for the answer to stand in the upper half.
            height: (screen.height * .34).clamp(240.0, 360.0),
            scene: _trek.scene.copyWith(air: air),
            title: '${_trek.name}, weather',
            home: false,
            wrapScene: (diorama) => _ChangingSky(air: air, child: diorama),
          ),
          if (report == null || day == null)
            SliverToBoxAdapter(
              child: weather.isLoading && !_busy
                  ? const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Center(child: TrailLoader(label: 'Asking for the forecast')),
                    )
                  : _NoAnswer(busy: _busy, onRetry: _askAgain),
            )
          else
            SliverList.list(children: _sections(report, day)),
          SliverPadding(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 28),
          ),
        ],
      ),
    );
  }

  List<Widget> _sections(WeatherReport report, WeatherDay day) {
    final access = accessLook(_trek, month: day.date.month).tone;
    // A trail that says no says so before anything that could sound like "go".
    final saysNo = access == Tone.danger || access == Tone.warn;
    return [
      if (saysNo)
        Padding(
          padding: Space.pageOf(context).copyWith(top: 4, bottom: 10),
          child: AccessLine(trek: _trek, month: day.date.month),
        ),
      WeatherAnswer(trek: _trek, report: report, day: day, time: _time),
      if (report.isLive && report.days.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: DayStrip(
            days: report.days,
            picked: day,
            now: ref.read(clockProvider)(),
            onPick: _pick,
          ),
        ),
      WeatherReasons(trek: _trek, report: report, day: day, busy: _busy, onRetry: _askAgain),
      if (!saysNo && _trek.access != Access.open)
        Padding(
          padding: Space.pageOf(context).copyWith(top: 10),
          child: AccessLine(trek: _trek, month: day.date.month),
        ),
      Padding(
        padding: Space.pageOf(context).copyWith(top: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hour(day: day, time: _time),
            const SizedBox(height: 10),
            HourRibbon(day: day, time: _time),
            const SizedBox(height: 22),
            _DayFigures(day: day, isLive: report.isLive),
          ],
        ),
      ),
      // A seasonal estimate is one typical day, so there is no week to show.
      if (report.isLive)
        WeekAhead(
          days: report.days,
          picked: day,
          now: ref.read(clockProvider)(),
          onPick: _pickAndShow,
        ),
      TopAndBottom(trek: _trek, day: day, atM: heightOf(report, _trek), isLive: report.isLive),
      Padding(
        padding: Space.pageOf(context).copyWith(top: 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RowGroup(
              children: [
                TrailRow(
                  icon: Icons.auto_awesome_outlined,
                  title: 'The night sky',
                  detail:
                      'Dark after ${Format.time(day.sunset)}. '
                      '${MoonShape.of(moonPhaseAt(day.sunset)).label}.',
                  onTap: () => context.push(Routes.sky(_trek.id)),
                ),
                TrailRow(
                  icon: Icons.backpack_outlined,
                  title: 'Packing list',
                  detail: 'For this trek and this time of year',
                  onTap: () => context.push(Routes.packing(_trek.id)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'This is about the weather and nothing else. Mountains make their own, and your leader '
              'and official warnings come first.',
              style: Type.small.soft(context),
            ),
          ],
        ),
      ),
    ];
  }
}

/// Lets one sky fade into another: the snow of Tuesday arrives.
class _ChangingSky extends StatelessWidget {
  const _ChangingSky({required this.air, required this.child});

  final Air air;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 900),
    transitionBuilder: plainFade,
    layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
    child: KeyedSubtree(key: ValueKey(air), child: child),
  );
}

/// The hour in hand, in words.
class _Hour extends StatelessWidget {
  const _Hour({required this.day, required this.time});

  final WeatherDay day;
  final SunTime time;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ListenableBuilder(
      listenable: time,
      builder: (context, _) => Text.rich(
        TextSpan(
          text: time.label,
          children: [
            TextSpan(text: '   ${hourInWords(day, time.clock)}', style: Type.small.soft(context)),
          ],
        ),
        style: Type.heading
            .ink(context)
            .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    ),
  );
}

/// The rest of the day in numbers.
class _DayFigures extends StatelessWidget {
  const _DayFigures({required this.day, required this.isLive});

  final WeatherDay day;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    final gust = (day.gustKmh ?? 0).round(), wind = day.windKmh.round();
    final wet = (day.rainPct / 10).round();
    final figures = [
      if (isLive)
        Figure(value: '${day.rainPct}', unit: '%', label: _amount(day), size: 24)
      else
        Figure(value: '$wet', unit: 'in 10', label: 'Days with rain or snow', size: 24),
      Figure(
        value: '$wind',
        unit: 'km/h',
        label: gust > wind ? 'Wind, gusts $gust' : 'Wind',
        size: 24,
      ),
      Figure(value: '${day.uv.round()}', label: 'UV at noon', size: 24),
      Figure(
        value: _hours(day.sunset.difference(day.sunrise)),
        unit: 'h',
        label: 'Of daylight',
        size: 24,
      ),
    ];
    return Column(
      children: [
        for (var i = 0; i < figures.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: figures[i]),
              const SizedBox(width: 12),
              Expanded(child: figures[i + 1]),
            ],
          ),
        ],
      ],
    );
  }

  static String _amount(WeatherDay day) {
    final words = fallInWords(day);
    final amount = words.contains(',') ? words.split(', ').last : null;
    final kind = words.split(' ').first;
    return amount == null ? 'Chance of ${kind.toLowerCase()}' : '$kind, $amount';
  }

  static String _hours(Duration time) => (time.inMinutes / 60).toStringAsFixed(1);
}

/// For the day the provider itself goes wrong. It falls back on the season, so
/// this should be rare.
class _NoAnswer extends StatelessWidget {
  const _NoAnswer({required this.busy, required this.onRetry});

  final bool busy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context).copyWith(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('No weather just now', style: Type.title.ink(context)),
        const SizedBox(height: 8),
        Text(
          'The forecast did not come through. Ask again when the signal is better.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 20),
        SunButton(label: 'Ask again', busy: busy, onPressed: onRetry, expand: false),
      ],
    ),
  );
}
