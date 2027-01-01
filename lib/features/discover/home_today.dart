import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/person.dart';
import '../../common/units.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/bookings.dart';
import '../../data/store/room.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// The walk of the day, and the one button someone with cold hands needs.
class TodayOnTrail extends ConsumerWidget {
  const TodayOnTrail({required this.trip, required this.day, super.key});

  final Trip trip;

  /// Null when the batch runs longer than the route's own plan.
  final TrekDay? day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = this.day;
    final live = ref.watch(myLiveTrekProvider);
    final walking = live.trekId == trip.trek.id && live.phase != LivePhase.idle;
    final tomorrow = day == null ? null : _dayOf(trip.trek, day.day + 1);
    final toCheckIn =
        (day == null || day.day == 1) && trip.booking.status == BookingStatus.confirmed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        if (day != null) ...[
          _DayFigures(day: day, last: day.day >= trip.batch.days),
          if (day.note.isNotEmpty) ...[
            const SizedBox(height: 14),
            HeightText(day.note, style: Type.body.ink(context)),
          ],
          const SizedBox(height: 22),
        ],
        if (toCheckIn) ...[
          SunButton(
            label: 'Show the pass',
            icon: Icons.qr_code_2_rounded,
            onPressed: () => context.push(Routes.pass(trip.booking.id)),
          ),
          const SizedBox(height: 10),
          QuietButton(
            label: walking ? 'Back to your walk' : 'Open the trail',
            icon: Icons.hiking_rounded,
            expand: true,
            onPressed: () => context.go(Routes.trail),
          ),
        ] else
          SunButton(
            label: walking ? 'Back to your walk' : 'Open the trail',
            icon: Icons.hiking_rounded,
            onPressed: () => context.go(Routes.trail),
          ),
        const SizedBox(height: 22),
        _RoomRow(trip: trip),
        if (tomorrow != null)
          TrailRow(
            icon: Icons.wb_twilight_rounded,
            title: 'Tomorrow: ${tomorrow.title}',
            detail: dayInWords(tomorrow),
            onTap: () => context.push(Routes.route(trip.trek.id)),
          ),
      ],
    );
  }
}

TrekDay? _dayOf(Trek trek, int day) => trek.itinerary.where((d) => d.day == day).firstOrNull;

/// What [trip] has planned for [dayNumber].
TrekDay? plannedDay(Trip trip, int dayNumber) => _dayOf(trip.trek, dayNumber);

/// "6 km, about 5 h on foot". A day without distance is a drive.
String dayInWords(TrekDay day) {
  final hours = 'about ${_hours(day.hours)} h';
  return day.km == 0 ? 'On the road, $hours' : '${Format.km(day.km)}, $hours on foot';
}

String _hours(double hours) =>
    hours == hours.roundToDouble() ? '${hours.round()}' : hours.toStringAsFixed(1);

class _DayFigures extends ConsumerWidget {
  const _DayFigures({required this.day, required this.last});

  final TrekDay day;

  /// The day they go home, and sleep wherever that is.
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drive = day.km == 0;
    final climb = day.toM - day.fromM;
    return Wrap(
      spacing: 30,
      runSpacing: 14,
      children: [
        if (!drive) Figure(value: _hours(day.km), unit: 'km', label: 'to walk'),
        Figure(
          value: _hours(day.hours),
          unit: 'h',
          label: drive ? 'on the road, about' : 'on foot, about',
        ),
        // A day that ends where it began goes up and comes back. How high, the
        // day's own words say better.
        if (!drive && climb != 0)
          Figure(
            value: Format.count(Format.altitudeValue(climb.abs(), feet: ref.feet)),
            unit: ref.feet ? 'ft' : 'm',
            label: '${climb > 0 ? 'higher' : 'lower'} ${last ? 'at the end' : 'tonight'}',
          ),
      ],
    );
  }
}

/// The last thing said in the batch room.
class _RoomRow extends ConsumerWidget {
  const _RoomRow({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(roomProvider(trip.batch.id)).lastOrNull;
    final author = last == null ? null : ref.watch(userByIdProvider(last.authorId));
    return TrailRow(
      leading: last == null ? null : PersonAvatar(last.authorId),
      icon: last == null ? Icons.forum_outlined : null,
      title: 'Batch room',
      detail: last == null
          ? 'Nobody has written yet'
          : '${author?.firstName ?? 'Someone'}: ${last.text}',
      onTap: () => context.push(Routes.room(trip.batch.id)),
    );
  }
}
