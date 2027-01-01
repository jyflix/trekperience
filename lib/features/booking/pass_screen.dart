import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/glide.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'pass_details.dart';
import 'pass_picture.dart';
import 'pass_ticket.dart';
import 'trip_lookup.dart';

/// The boarding pass: a ticket to turn over, stamped when the leader checks
/// people in. It needs no signal.
class PassScreen extends ConsumerStatefulWidget {
  const PassScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  ConsumerState<PassScreen> createState() => _PassScreenState();
}

class _PassScreenState extends ConsumerState<PassScreen> {
  final _scroll = ScrollController();
  bool _back = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Turns the pass over, and brings it into view: whoever asks for the code
  /// from the foot of the page is standing in front of a scanner.
  void _turn() {
    setState(() => _back = !_back);
    _scroll.glideTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripByIdProvider(widget.bookingId));
    final me = ref.watch(currentUserProvider);
    if (trip == null) return const _NoPass();
    if (trip.booking.userId != me?.id) return _NotYours(trip);

    final booking = trip.booking;
    final scannable =
        booking.status == BookingStatus.confirmed || booking.status == BookingStatus.checkedIn;
    return ScreenLight(
      // A dim screen is the usual reason a scanner gives up.
      level: 1,
      enabled: _back && scannable,
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  TrailBar(
                    title: trip.trek.name,
                    actions: [
                      RoundAction(
                        icon: Icons.ios_share_rounded,
                        label: 'Share as a picture',
                        onPressed: () => sharePass(context, trip),
                      ),
                    ],
                  ),
                  SliverPadding(
                    padding: Space.pageOf(context).copyWith(bottom: 36),
                    sliver: SliverList.list(
                      children: [
                        Ascend(
                          rise: 120,
                          duration: const Duration(milliseconds: 900),
                          child: PassTicket(
                            trip: trip,
                            showBack: _back,
                            sceneHeight: (MediaQuery.sizeOf(context).height * .22).clamp(124, 200),
                            onTurned: (back) => setState(() => _back = back),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (scannable) const _Offline(),
                        PassDetails(trip),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            BottomDock(
              child: SunButton(
                label: switch ((_back, scannable)) {
                  (true, _) => 'Turn back',
                  (false, true) => 'Show the code',
                  (false, false) => 'Turn it over',
                },
                icon: _back || !scannable ? Icons.flip_rounded : Icons.qr_code_2_rounded,
                onPressed: _turn,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(Icons.signal_cellular_off_rounded, size: 16, color: context.palette.inkSoft),
      const SizedBox(width: 7),
      Flexible(
        child: Text(
          'Works without signal. The code is on this phone.',
          style: Type.small.soft(context),
        ),
      ),
    ],
  );
}

class _NoPass extends StatelessWidget {
  const _NoPass();

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Pass',
    children: [
      EmptyState(
        title: 'There is no such pass',
        message: 'The booking is not on this phone. Your own passes are with your trips.',
        action: 'My trips',
        onAction: () => context.push(Routes.trips),
      ),
    ],
  );
}

/// Somebody else's pass. Says whose job it is to see it, and where people who
/// run the batch find what they need.
class _NotYours extends ConsumerWidget {
  const _NotYours(this.trip);

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(runsBatchProvider(trip.batch.id));
    final role = ref.watch(roleProvider);
    final (message, action, route) = switch (role) {
      Role.leader when runs => (
        'A pass opens only for the person who booked. You find everyone on this batch in your '
            'roster, and check them in there.',
        'Open the roster',
        Routes.roster,
      ),
      Role.organiser when runs => (
        'A pass opens only for the person who booked. Their booking is with the batch.',
        'Open the batch',
        Routes.editBatch(trip.batch.id),
      ),
      _ => ('A pass opens only for the person who booked it.', 'My trips', Routes.trips),
    };
    return TrailPage(
      title: 'Pass',
      children: [
        EmptyState(
          scene: trip.trek.scene,
          title: 'This pass is not yours',
          message: message,
          action: action,
          onAction: () => role == Role.leader && runs ? context.go(route) : context.push(route),
        ),
      ],
    );
  }
}
