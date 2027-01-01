import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../common/weather_glyph.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/weather/weather.dart';
import '../../data/weather/weather_provider.dart';
import '../../domain/domain.dart';
import 'home_plan.dart';
import 'season_data.dart' show degrees;
import 'trek_status.dart';

/// Walks the party in the scene to where the trip stands: how ready someone is
/// before it, and the day on the trail during it.
///
/// It waits while the page is covered, so that coming back from packing shows
/// what the packing was good for.
class PartyWalk extends StatefulWidget {
  const PartyWalk({required this.to, required this.builder, super.key});

  /// 0 at the foot of the path, 1 at its end. Null when nobody is walking.
  final double? to;
  final Widget Function(BuildContext context, double? at) builder;

  @override
  State<PartyWalk> createState() => _PartyWalkState();
}

class _PartyWalkState extends State<PartyWalk> with SingleTickerProviderStateMixin {
  late final _at = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  void _set() {
    final to = widget.to;
    if (to == null || to == _at.value) return;
    if (Motion.reduced(context)) {
      _at.value = to;
    } else if (TickerMode.valuesOf(context).enabled) {
      _at.animateTo(to, curve: Motion.cross);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _set();
  }

  @override
  void didUpdateWidget(PartyWalk old) {
    super.didUpdateWidget(old);
    if (old.to != widget.to) _set();
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _at,
    builder: (context, _) => widget.builder(context, widget.to == null ? null : _at.value),
  );
}

/// What stands in the scene: a milestone at the edge of the page, and level
/// with its top the weather. Under the weather the path stays free for those
/// who walk on it.
class HeaderFoot extends StatelessWidget {
  const HeaderFoot({required this.trip, required this.stone, super.key});

  final Trip trip;
  final Widget stone;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: HeaderStone.height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: WeatherPill(trek: trip.trek),
          ),
        ),
        const SizedBox(width: 12),
        stone,
      ],
    ),
  );
}

/// The stone in the header. It rises out of the ground.
class HeaderStone extends StatelessWidget {
  const HeaderStone({
    required this.cap,
    required this.name,
    required this.detail,
    required this.label,
    required this.onTap,
    super.key,
  });

  /// On the painted cap.
  final String cap;

  /// On the face, large.
  final String name;

  /// Under [name].
  final String detail;

  /// For screen readers.
  final String label;
  final VoidCallback onTap;

  static const double height = 138, _width = 104;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: label,
    focusRadius: const BorderRadius.vertical(top: Radius.circular(_width / 2)),
    child: ClipRect(
      // Room for the grass on both sides.
      clipper: const _GroundClip(),
      child: Reveal(
        duration: Motion.grand,
        builder: (context, t) => Transform.translate(
          offset: Offset(0, (1 - t) * height),
          child: RoadStone(
            cap: context.palette.sun,
            width: _width,
            height: height,
            onCap: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  cap,
                  style: Type.smallStrong.copyWith(color: StonePaint.ink, fontSize: 15),
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SnugText(
                    name,
                    align: TextAlign.center,
                    style: Type.heading.copyWith(color: StonePaint.ink, fontSize: 18),
                  ),
                  const SizedBox(height: 1),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      detail,
                      style: Type.small.copyWith(color: StonePaint.inkSoft, height: 1.2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _GroundClip extends CustomClipper<Rect> {
  const _GroundClip();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-30, -10, size.width + 30, size.height + 4);

  @override
  bool shouldReclip(_GroundClip old) => false;
}

/// The weather up there, with where it comes from. Opens the forecast.
class WeatherPill extends ConsumerWidget {
  const WeatherPill({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(weatherProvider(trek.id)).value;
    if (report == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final today = report.today;
    final range = '${degrees(today.minC)} to ${degrees(today.maxC)}';
    final source = weatherSource(report, now);
    return Ascend(
      child: Pressable(
        onTap: () => context.push(Routes.weather(trek.id)),
        label: 'Weather at ${trek.high.name}: $range, ${today.kind.label}. $source',
        focusRadius: BorderRadius.circular(16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0x8C101B24),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WeatherGlyph(today.kind, size: 30, night: !report.now.isDay),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        range,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.smallStrong.copyWith(color: Colors.white),
                      ),
                      Text(
                        source,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.caption.copyWith(color: const Color(0xFFD5DEE4), height: 1.25),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Weather never appears without where it comes from.
String weatherSource(WeatherReport report, DateTime now) => report.isLive
    ? 'Open-Meteo, ${Format.ago(report.fetchedAt, now)}'
    : 'Typical for ${Format.month(report.today.date.month)}';

/// The stone that says where and when to be.
class MeetingStone extends StatelessWidget {
  const MeetingStone(this.trip, {super.key});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final batch = trip.batch;
    final time = Format.time(reportTime(batch));
    return HeaderStone(
      cap: shortDay(batch.start),
      name: placeOf(batch.meetingPoint),
      detail: time,
      label:
          'Report at ${batch.meetingPoint} on ${Format.day(batch.start)} at $time. '
          'Opens your pass',
      onTap: () => context.push(Routes.pass(trip.booking.id)),
    );
  }
}

/// The stone that says how high tonight's bed is.
class TonightStone extends ConsumerWidget {
  const TonightStone({required this.trip, required this.day, super.key});

  final Trip trip;
  final TrekDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final height = ref.altitude(day.toM);
    return HeaderStone(
      cap: 'Tonight',
      name: height,
      detail: 'asleep',
      label: 'Tonight you sleep at $height. Opens the route',
      onTap: () => context.push(Routes.route(trip.trek.id)),
    );
  }
}

/// The reporting time on the first day.
DateTime reportTime(Batch batch) {
  final parts = batch.reportAt.split(':');
  final start = batch.start;
  return DateTime(
    start.year,
    start.month,
    start.day,
    int.tryParse(parts.first) ?? 0,
    parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
  );
}
