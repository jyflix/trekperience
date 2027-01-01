import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../common/samples.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../data/store/bookings.dart';
import 'pass_ticket.dart';
import 'ticket_back.dart';
import 'ticket_front.dart';
import 'ticket_layout.dart';
import 'trip_words.dart';

/// Both sides of a pass next to each other, flat, for sending or printing.
class PassPicture extends StatelessWidget {
  const PassPicture(this.trip, {super.key});

  final Trip trip;

  static const _side = 350.0;
  static const _margin = 26.0;
  static const width = _side * 2 + _margin * 3;

  static const _noLight = AlwaysStoppedAnimation<double>(-1);

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Material(
      color: context.palette.ground,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(_margin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SameHeight(
                gap: _margin,
                children: [
                  TicketFront(
                    trip: trip,
                    light: _noLight,
                    stub: PassTicket.stub,
                    sceneHeight: 190,
                    alive: false,
                  ),
                  TicketBack(trip: trip, light: _noLight, stub: PassTicket.stub),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                sampleTripNote,
                textAlign: TextAlign.center,
                style: Type.smallStrong.ink(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Draws the picture somewhere out of sight, then hands it to the phone to
/// share.
Future<void> sharePass(BuildContext context, Trip trip) async {
  final key = GlobalKey();
  final overlay = Overlay.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      left: MediaQuery.sizeOf(context).width + 40,
      top: 0,
      child: UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(key: key, child: PassPicture(trip)),
      ),
    ),
  );
  overlay.insert(entry);
  // One frame to lay it out, one more for the scene to be painted.
  await WidgetsBinding.instance.endOfFrame;
  await WidgetsBinding.instance.endOfFrame;
  if (context.mounted) {
    await Outside.sharePicture(
      context,
      key,
      name: 'Pass ${trip.booking.code}',
      text:
          '${trip.trek.name}, ${trip.batch.dates}. Report at ${trip.batch.meetingPoint}, '
          '${trip.batch.reportTime}. Code ${trip.booking.code}.\n\n$sampleTripNote',
    );
  }
  entry
    ..remove()
    ..dispose();
}
