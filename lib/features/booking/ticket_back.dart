import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/catalog/helplines_data.dart';
import '../../data/seed/people.dart';
import '../../data/store/bookings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'pass_qr.dart';
import 'pass_ticket.dart';
import 'ticket_front.dart';
import 'ticket_layout.dart';
import 'ticket_paper.dart';
import 'trip_words.dart';

/// The back of a pass: the code to hold out, who is in, and who to ring.
class TicketBack extends ConsumerWidget {
  const TicketBack({required this.trip, required this.light, required this.stub, super.key});

  final Trip trip;
  final ValueListenable<double> light;
  final double stub;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trip(:batch, :booking, :trek) = trip;
    final leader = ref.watch(userByIdProvider(batch.leaderId ?? ''));
    return TicketPaper(
      stub: stub,
      light: light,
      seed: trek.scene.seed,
      child: TicketFace(
        pictureHeight: 0,
        // A cancelled pass has no code to show, so its news takes that place.
        picture: booking.isCancelled
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: TicketFront.margin),
                child: Center(child: _Cancelled(booking)),
              )
            : const SizedBox(),
        print: Padding(
          padding: const EdgeInsets.fromLTRB(TicketFront.margin, 20, TicketFront.margin, 12),
          child: Column(
            children: [
              if (!booking.isCancelled) ...[
                _Head(trip: trip, leader: leader),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, box) => PassQr(
                    BoardingPass.of(booking, batch).encode(),
                    size: math.min(box.maxWidth - 24, 246),
                    label: 'QR code of ${booking.code}, for the leader to scan',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _Code(booking),
              const SizedBox(height: 12),
              _WhoIsIn(booking),
            ],
          ),
        ),
        stub: SizedBox(
          height: stub,
          child: _Numbers(trip: trip, leader: leader),
        ),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.trip, required this.leader});

  final Trip trip;
  final AppUser? leader;

  @override
  Widget build(BuildContext context) {
    final booking = trip.booking;
    final (title, detail) = switch (booking.status) {
      BookingStatus.completed => ('This trek is behind you', 'The code is kept as a keepsake.'),
      BookingStatus.checkedIn => (
        booking.bookerGoes ? 'You are checked in' : 'Everybody is checked in',
        'Nobody needs to scan this again.',
      ),
      _ => (
        'Show this to ${leader?.firstName ?? 'your leader'}',
        'At ${trip.batch.meetingPoint}, ${trip.batch.reportTime}',
      ),
    };
    return Column(
      children: [
        Text(title, textAlign: TextAlign.center, style: Type.title.ink(context)),
        const SizedBox(height: 3),
        Text(detail, textAlign: TextAlign.center, style: Type.small.soft(context)),
      ],
    );
  }
}

class _Cancelled extends StatelessWidget {
  const _Cancelled(this.booking);

  final Booking booking;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('This pass is cancelled', textAlign: TextAlign.center, style: Type.title.ink(context)),
      const SizedBox(height: 14),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          Format.inr(booking.returnedInr),
          style: Type.figure(54, weight: 700).copyWith(color: context.palette.ink, height: 1.1),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        'came back to you, of ${Format.inr(booking.paidInr)}',
        textAlign: TextAlign.center,
        style: Type.body.soft(context),
      ),
    ],
  );
}

class _Code extends StatelessWidget {
  const _Code(this.booking);

  final Booking booking;

  @override
  Widget build(BuildContext context) => Semantics(
    // Letter by letter, the way it is read out over a bad line.
    label: 'Code ${booking.code.split('').join(' ')}',
    excludeSemantics: true,
    child: Text(
      booking.code,
      style: Type.figure(27, weight: 700, width: 96).copyWith(
        color: booking.isCancelled ? context.palette.inkFaint : context.palette.ink,
        decoration: booking.isCancelled ? TextDecoration.lineThrough : null,
      ),
    ),
  );
}

/// Everyone on the booking and whether the leader has ticked them off.
class _WhoIsIn extends StatelessWidget {
  const _WhoIsIn(this.booking);

  final Booking booking;

  static const _room = 4;

  @override
  Widget build(BuildContext context) {
    final people = booking.people;
    final shown = people.length <= _room ? people : people.take(_room - 1).toList();
    final rest = people.skip(shown.length);
    final restIn = rest.where((p) => booking.checkedInIds.contains(p.id)).length;
    return Column(
      children: [
        for (final person in shown)
          _PersonLine(
            name: person.name,
            isIn: booking.checkedInIds.contains(person.id),
            off: booking.isCancelled,
          ),
        if (rest.isNotEmpty)
          _PersonLine(
            name: 'and ${rest.length} more',
            isIn: restIn == rest.length,
            detail: restIn == 0 || restIn == rest.length ? null : '$restIn checked in',
            off: booking.isCancelled,
          ),
      ],
    );
  }
}

class _PersonLine extends StatelessWidget {
  const _PersonLine({required this.name, required this.isIn, required this.off, this.detail});

  final String name;
  final bool isIn;
  final bool off;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final title = SnugText(name, lines: null, style: Type.label.ink(context));
    final state = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: Motion.base,
          switchInCurve: Curves.easeOutBack,
          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
          child: Icon(
            isIn ? Icons.check_circle_rounded : Icons.circle_outlined,
            key: ValueKey(isIn),
            size: 18,
            color: isIn ? c.good : c.inkFaint,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          detail ?? (isIn ? 'Checked in' : 'Not in yet'),
          style: Type.smallStrong.copyWith(color: isIn ? c.good : c.inkSoft),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: MergeSemantics(
        child: PassTicket.isLarge(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [title, if (!off) state],
              )
            : Row(
                children: [
                  Expanded(child: title),
                  if (!off) ...[const SizedBox(width: 10), state],
                ],
              ),
      ),
    );
  }
}

/// Two numbers that matter when something goes wrong, each with the person it
/// reaches.
class _Numbers extends ConsumerWidget {
  const _Numbers({required this.trip, required this.leader});

  final Trip trip;
  final AppUser? leader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organiser = ref.watch(userByIdProvider(trip.batch.organiserId));
    final person = leader ?? organiser;
    final emergency = helplinesFor(
      helplines,
      trip.trek.state,
      district: trip.trek.district,
    ).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            if (person != null && person.phone.isNotEmpty)
              Expanded(
                flex: 6,
                child: _Number(
                  name: person.name,
                  detail: leader != null ? 'Your leader' : 'Organiser',
                  number: person.phone,
                  demo: isSampleNumber(person.phone),
                ),
              ),
            if (emergency != null)
              Expanded(
                flex: 4,
                child: _Number(
                  name: emergency.name,
                  detail: box.maxWidth < 280 ? null : 'Anywhere in India',
                  number: emergency.numbers.first,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({
    required this.name,
    required this.detail,
    required this.number,
    this.demo = false,
  });

  final String name;
  final String? detail;
  final String number;

  /// Nobody answers it.
  final bool demo;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: () => Outside.call(context, number),
      label: [
        'Call $name',
        ?detail,
        number,
        if (demo) 'a demo number that does not ring',
      ].join(', '),
      focusRadius: Corners.controlAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SnugText(
              name,
              lines: PassTicket.isLarge(context) ? 2 : 1,
              style: Type.smallStrong.ink(context),
            ),
            if (detail case final detail?)
              Text(
                demo ? '$detail, demo number' : detail,
                maxLines: PassTicket.isLarge(context) ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                style: Type.small.soft(context),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.call_rounded, size: 17, color: c.good),
                const SizedBox(width: 5),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(number, style: Type.figure(17, width: 84).ink(context)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
