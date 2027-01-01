import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/scenery/scene_spec.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'ride_painter.dart';
import 'road_painter.dart';

/// Someone in a ride.
typedef Rider = ({String id, Role role, bool me});

/// The shared cab, bus or train of a plan, in front of the place it is going
/// to. When someone joins they climb in, their rucksack lands on the roof and
/// the springs give under them.
class Ride extends StatefulWidget {
  const Ride({
    required this.mode,
    required this.seats,
    required this.riders,
    required this.scene,
    this.backdrop,
    super.key,
  });

  /// One of [BuddyPlan.modes].
  final String mode;

  /// How many fit, whoever planned it included.
  final int seats;

  /// Whoever planned it first.
  final List<Rider> riders;

  /// Where it is going. Lights the ride too.
  final SceneSpec scene;

  /// The view behind it, if the caller has one that moves.
  final Widget? backdrop;

  @override
  State<Ride> createState() => _RideState();
}

class _RideState extends State<Ride> with SingleTickerProviderStateMixin {
  static const _seconds = 2.0;

  /// A moment for the finger to lift and the page to bring the ride into view.
  static const _wait = .25;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
    value: 1,
  );

  /// Who sits where, from the front. Nobody moves up when someone gets out.
  late List<Rider?> _now = _seated(const []);
  late List<Rider?> _before = _now;

  List<Rider?> _seated(List<Rider?> before) {
    final waiting = [...widget.riders];
    final seats = List<Rider?>.filled(widget.seats, null);
    for (var i = 0; i < math.min(before.length, seats.length); i++) {
      final at = waiting.indexWhere((rider) => rider.id == before[i]?.id);
      if (at >= 0) seats[i] = waiting.removeAt(at);
    }
    for (final rider in waiting) {
      final free = seats.indexOf(null);
      if (free >= 0) seats[free] = rider;
    }
    return seats;
  }

  @override
  void didUpdateWidget(Ride old) {
    super.didUpdateWidget(old);
    final next = _seated(_now);
    if (listEquals(next, _now)) return;
    _before = _now;
    _now = next;
    Motion.reduced(context) ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// What each window shows [s] seconds after the last change.
  List<RideSeat> _windows(double s) => [
    for (final (i, rider) in _now.indexed)
      switch ((i < _before.length ? _before[i] : null, rider)) {
        (final was?, null) when s < _wait + .5 => RideSeat(
          cap: was.role,
          coat: coatOf(was.id),
          there: 1 - clamp01((s - _wait) / .4),
          lift: Curves.easeIn.transform(clamp01((s - _wait) / .45)),
        ),
        (_, null) => const RideSeat(),
        (final was, final rider?) when was?.id != rider.id => RideSeat(
          cap: rider.role,
          coat: coatOf(rider.id),
          me: rider.me,
          there: clamp01((s - _wait) / .5),
          lift: 1 - Curves.bounceOut.transform(clamp01((s - _wait - .2) / .75)),
        ),
        (_, final rider?) => RideSeat(cap: rider.role, coat: coatOf(rider.id), me: rider.me),
      },
  ];

  /// The springs, pressed down by whoever sat down and up by whoever got out.
  double _dip(double s) {
    final more = _now.nonNulls.length - _before.nonNulls.length;
    final since = s - _wait - .22;
    if (more == 0 || since <= 0) return 0;
    return more.sign * .06 * math.exp(-4.2 * since) * math.sin(13 * since);
  }

  @override
  Widget build(BuildContext context) {
    final light = Light.at(widget.scene.hour, widget.scene.air);
    final train = widget.mode == 'Train';
    final taken = widget.riders.length;
    return Semantics(
      container: true,
      image: true,
      label:
          '${widget.mode}, $taken of ${Format.plural(widget.seats, 'seat')} taken'
          '${widget.riders.any((rider) => rider.me) ? ', one of them yours' : ''}',
      child: LayoutBuilder(
        builder: (context, box) {
          final length = RidePainter.lengthFor(widget.mode, widget.seats);
          // A train is long enough to hide the view, so it keeps further away.
          final tall = box.maxHeight * (train ? .40 : .46);
          final unit = math.min((box.maxWidth - 34) / length, tall).clamp(40.0, 112.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 24,
                child: widget.backdrop ?? Diorama(scene: widget.scene, alive: false),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 58,
                child: CustomPaint(painter: RoadPainter(light, rails: train)),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 38 - RidePainter.ground,
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: Motion.reduced(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 1100),
                    transitionBuilder: (child, drive) => _driving(child, drive),
                    child: RepaintBoundary(
                      key: ValueKey(widget.mode),
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, _) {
                          final s = _c.value * _seconds;
                          return CustomPaint(
                            size: Size.infinite,
                            painter: RidePainter(
                              mode: widget.mode,
                              seats: _windows(s),
                              light: light,
                              unit: unit,
                              dip: _dip(s),
                              wave: math.sin(s * 15) * clamp01(1 - s / _seconds),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// One ride leaves to the right while the next pulls in from the left.
  Widget _driving(Widget child, Animation<double> drive) {
    final coming = child.key == ValueKey(widget.mode);
    return SlideTransition(
      position: CurvedAnimation(
        parent: drive,
        // The road is clear before the next one comes.
        curve: const Interval(.3, 1, curve: Motion.ascend),
        reverseCurve: const Interval(.5, 1, curve: Curves.easeOutSine),
      ).drive(Tween(begin: Offset(coming ? -1.1 : 1.1, 0), end: Offset.zero)),
      child: child,
    );
  }
}

/// The ride of a plan that has been posted, with everyone who has a seat.
class PlanRide extends ConsumerWidget {
  const PlanRide(this.post, {this.backdrop, super.key});

  final Post post;
  final Widget? backdrop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = post.buddy!;
    final me = ref.watch(currentUserProvider.select((user) => user?.id));
    return Ride(
      mode: plan.mode,
      seats: plan.seats + 1,
      riders: [
        for (final id in [post.authorId, ...plan.joined])
          (id: id, role: ref.watch(userByIdProvider(id))?.role ?? Role.explorer, me: id == me),
      ],
      scene: sceneOf(ref, post.trekId),
      backdrop: backdrop,
    );
  }
}

/// The view at the far end of the road: the trek's own, or hills that could be
/// anywhere while nobody has said which trek.
SceneSpec sceneOf(WidgetRef ref, String? trekId) =>
    (trekId == null ? null : ref.watch(trekByIdProvider(trekId))?.scene) ?? somewhere;

const somewhere = SceneSpec(
  seed: 23,
  land: Landform.rolling,
  ground: Ground.meadow,
  flora: Flora.broadleaf,
  hour: 8.2,
  relief: .55,
);
