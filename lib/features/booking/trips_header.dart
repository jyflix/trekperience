import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import 'days_ridge.dart';
import 'trip_stage.dart';
import 'trip_words.dart';

/// The next trip, large, at the top of the trips page. The group walks in from
/// the day they booked to where they are today while the days are counted down.
class TripsHeader extends StatefulWidget {
  const TripsHeader({required this.trip, required this.today, super.key});

  final Trip trip;
  final DateTime today;

  @override
  State<TripsHeader> createState() => _TripsHeaderState();
}

class _TripsHeaderState extends State<TripsHeader> with SingleTickerProviderStateMixin {
  static const walk = Duration(milliseconds: 2100);

  late final _clock = AnimationController(vsync: this, duration: walk);
  late final _walked = CurvedAnimation(parent: _clock, curve: Motion.cross);
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    Motion.reduced(context) ? _clock.value = 1 : _clock.forward();
  }

  @override
  void didUpdateWidget(TripsHeader old) {
    super.didUpdateWidget(old);
    // After the next trip was cancelled another one takes its place.
    if (old.trip.booking.id != widget.trip.booking.id && !Motion.reduced(context)) {
      _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _walked.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
    pinned: true,
    delegate: _Delegate(
      trip: widget.trip,
      stage: TripStage.of(widget.trip, widget.today),
      walked: _walked,
      top: MediaQuery.paddingOf(context).top,
      // Asks the page rather than the navigator, which also counts open sheets.
      onBack: ModalRoute.canPopOf(context) ?? false ? () => Navigator.of(context).maybePop() : null,
    ),
  );
}

class _Delegate extends SliverPersistentHeaderDelegate {
  const _Delegate({
    required this.trip,
    required this.stage,
    required this.walked,
    required this.top,
    required this.onBack,
  });

  final Trip trip;
  final TripStage stage;
  final Animation<double> walked;
  final double top;
  final VoidCallback? onBack;

  @override
  double get maxExtent => top + 376;

  @override
  double get minExtent => top + 62;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    final c = context.palette;
    final scene = trip.trek.scene;
    final light = Light.at(scene.hour, scene.air);
    final open = clamp01(1 - t * 1.05);
    return AnnotatedRegion(
      value: TrailTheme.overScene,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                top: -shrink * .4,
                left: 0,
                right: 0,
                height: maxExtent - 96,
                child: RepaintBoundary(
                  child: TiltBuilder(
                    builder: (_, tilt) => Diorama(scene: scene, shift: tilt, alive: t < .98),
                  ),
                ),
              ),
              _Wash(closed: t, sky: light.skyTop),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: DaysRidgePainter(
                      walked: walked,
                      stage: stage,
                      people: trip.booking.heads,
                      light: light,
                      c: c,
                      open: open,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: Space.sideOf(context),
                right: Space.sideOf(context),
                bottom: 2,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: clamp01(1.25 - t * 2.4),
                    child: _Countdown(trip: trip, stage: stage),
                  ),
                ),
              ),
              _names(t, side: Space.sideOf(context)),
              if (onBack case final back?)
                Positioned(
                  left: Space.sideOf(context),
                  top: top + 8,
                  child: RoundAction(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onScene: true,
                    onPressed: back,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The trek's name while the picture is open, the page's once it is closed.
  Widget _names(double t, {required double side}) {
    final left = onBack == null ? side : side + 60;
    const shade = [
      Shadow(color: Color(0x99071C2E), blurRadius: 14),
      Shadow(color: Color(0x66071C2E), blurRadius: 3),
    ];
    return Positioned(
      left: 0,
      right: side,
      top: top,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(left: side, top: onBack == null ? 11 : 66),
            child: Opacity(
              opacity: clamp01(1 - t * 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stage.isOn ? 'On now' : 'Your next trip',
                    style: Type.smallStrong.copyWith(color: Colors.white, shadows: shade),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    header: true,
                    child: Text(
                      trip.trek.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Type.display.copyWith(color: Colors.white, shadows: shade),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${trip.batch.dates}, ${trip.batch.weekdays}',
                    style: Type.bodyStrong.copyWith(color: Colors.white, shadows: shade),
                  ),
                ],
              ),
            ),
          ),
          if (t > .6)
            Padding(
              padding: EdgeInsets.only(left: left, top: 19),
              child: Opacity(
                opacity: clamp01(t * 3.2 - 2.2),
                child: Text('My trips', style: Type.heading.copyWith(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_Delegate old) => true;
}

/// Darkens the sky behind the words, and turns the closed header into a strip
/// of that sky.
class _Wash extends StatelessWidget {
  const _Wash({required this.closed, required this.sky});

  final double closed;
  final Color sky;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(
              2 * Space.sideOf(context) / MediaQuery.sizeOf(context).width - 1,
              -.7,
            ),
            radius: .95,
            colors: [
              const Color(0xFF06182A).withValues(alpha: lerp(.42, .1, closed)),
              const Color(0x0006182A),
            ],
          ),
        ),
        child: ColoredBox(
          color: Color.lerp(
            sky,
            const Color(0xFF14394F),
            .35,
          )!.withValues(alpha: clamp01(closed * 1.5 - .4)),
        ),
      ),
    ),
  );
}

/// The days as a number, and where to be when they are over.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.trip, required this.stage});

  final Trip trip;
  final TripStage stage;

  @override
  Widget build(BuildContext context) {
    final batch = trip.batch;
    final figure = Type.figure(66, weight: 720).copyWith(color: context.palette.ink, height: 1);
    return Semantics(
      container: true,
      label:
          '${stage.isOn ? 'Day ${stage.figure} of ${batch.days}' : '${Format.days(stage.figure)} to go'}. '
          '${Format.day(batch.start)}, ${batch.reportTime}, ${batch.meetingPoint}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (stage.isOn) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 9, right: 8),
              child: Text('Day', style: Type.bodyStrong.ink(context)),
            ),
            Text('${stage.figure}', style: figure),
          ] else
            RollingNumber(
              stage.figure,
              from: Motion.reduced(context) ? null : stage.from,
              duration: _TripsHeaderState.walk,
              curve: Motion.cross,
              style: figure,
            ),
          Padding(
            padding: const EdgeInsets.only(left: 9, bottom: 9),
            child: Text(
              stage.words,
              style: Type.bodyStrong.copyWith(color: context.palette.ink, height: 1.2),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Ascend(
              order: 8,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Text(
                  stage.isOn && stage.figure > 1
                      ? 'Back on ${Format.day(batch.end)}'
                      : '${stage.isOn ? 'Today' : Format.day(batch.start)}, ${batch.reportTime}\n'
                            '${batch.meetingPoint}',
                  textAlign: TextAlign.right,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Type.small.soft(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
