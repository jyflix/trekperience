import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'pass_ticket.dart';
import 'ticket_front.dart';
import 'trip_words.dart';

/// Where the flow ends: the pass comes up out of the slide that paid for it,
/// under prayer flags in the Himalaya and marigold petals anywhere else.
class BookingDone extends ConsumerStatefulWidget {
  const BookingDone(this.trip, {super.key});

  final Trip trip;

  @override
  ConsumerState<BookingDone> createState() => _BookingDoneState();
}

class _BookingDoneState extends ConsumerState<BookingDone> with TickerProviderStateMixin {
  /// 1 while the pass is still in the slot, 0 once it lies there.
  late final _slot = AnimationController.unbounded(vsync: this, value: 1);

  /// After it has landed the climb is drawn on it, and light runs over it.
  late final _after = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late final _light = _after.drive(
    Tween(begin: -.6, end: 1.5).chain(CurveTween(curve: Curves.easeInOut)),
  );
  late final _climb = CurvedAnimation(parent: _after, curve: Motion.cross);
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    _rise();
  }

  Future<void> _rise() async {
    if (Motion.reduced(context)) {
      _slot.value = 0;
      _after.value = 1;
      Haptics.land();
      return;
    }
    await _slot.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 1000),
          bounce: .14,
        ),
        1,
        0,
        0,
      ),
    );
    if (!mounted) return;
    Haptics.land();
    await _after.forward();
  }

  @override
  void dispose() {
    _slot.dispose();
    _climb.dispose();
    _after.dispose();
    super.dispose();
  }

  /// "You, Tejas and 2 more are in. It starts in 6 days."
  String _news(int days) {
    final booking = widget.trip.booking;
    final others = [
      for (final person in booking.people)
        if (!person.isSelf) firstName(person.name),
    ];
    final mine = others.length < booking.heads;
    final who = switch ((mine, others.length)) {
      (false, 1) => '${others.single} is',
      _ => '${namesOf([if (mine) 'You', ...others])} are',
    };
    return '$who in. It starts ${whenWords(days)}.';
  }

  @override
  Widget build(BuildContext context) {
    final Trip(:booking, :batch, :trek) = widget.trip;
    final himalaya = trek.region.isHimalayan;
    final inset = MediaQuery.paddingOf(context).top;
    final size = MediaQuery.sizeOf(context);
    final scaler = PassTicket.scalerOf(context);
    final bar = inset + 58;
    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              SizedBox(height: bar),
              Expanded(
                child: SingleChildScrollView(
                  padding: Space.pageOf(context).copyWith(top: himalaya ? 98 : 14, bottom: 22),
                  child: Column(
                    children: [
                      AnimatedBuilder(
                        animation: _slot,
                        builder: (_, child) => Transform(
                          alignment: Alignment.topCenter,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .001)
                            ..translateByDouble(0, _slot.value * size.height * .8, 0, 1)
                            ..rotateX(lerp(0, -.5, _slot.value.clamp(-.2, 1))),
                          child: child,
                        ),
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(textScaler: scaler),
                          child: TicketFront(
                            trip: widget.trip,
                            light: _light,
                            drawn: _climb,
                            stub: scaler.scale(PassTicket.stub),
                            sceneHeight: (size.height * (himalaya ? .16 : .22)).clamp(110, 190),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Ascend(
                        order: 9,
                        child: Text(
                          _news(ref.watch(todayProvider).daysUntil(batch.start)),
                          textAlign: TextAlign.center,
                          style: Type.body.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              BottomDock(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final open = SunButton(
                      label: 'Open pass',
                      onPressed: () => context.pushReplacement(Routes.pass(booking.id)),
                    );
                    // Whoever only books for others has nothing to pack.
                    if (!booking.bookerGoes) return open;
                    final pack = QuietButton(
                      label: 'Pack for it',
                      expand: true,
                      onPressed: () => context.pushReplacement(Routes.packing(trek.id)),
                    );
                    return MediaQuery.textScalerOf(context).scale(16) > 21
                        ? Column(children: [open, const SizedBox(height: 10), pack])
                        : Row(
                            children: [
                              Expanded(flex: 4, child: pack),
                              const SizedBox(width: 12),
                              Expanded(flex: 5, child: open),
                            ],
                          );
                  },
                ),
              ),
            ],
          ),
          if (himalaya)
            Positioned(
              left: -14,
              right: -14,
              top: bar - 6,
              child: const PrayerFlags(height: 110, sag: .2),
            )
          else
            const Positioned.fill(child: PetalFall(colors: PetalFall.genda)),
          Positioned(
            left: Space.sideOf(context),
            right: Space.sideOf(context),
            top: inset + 6,
            child: Row(
              children: [
                RoundAction(
                  icon: Icons.close_rounded,
                  label: 'Close',
                  onPressed: () => context.pushReplacement(Routes.trips),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text('Booked', style: Type.title.ink(context)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
