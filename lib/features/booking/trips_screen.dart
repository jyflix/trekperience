import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/account_switcher.dart';
import '../../common/review_sheet.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/space.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/reviews.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'small_ticket.dart';
import 'trip_lookup.dart';
import 'trip_todo.dart';
import 'trip_words.dart';
import 'trips_header.dart';

/// Everything someone has booked: the next trip with what is left to do for it,
/// then the rest as a wallet of tickets, whole, used and cancelled.
class TripsScreen extends ConsumerWidget {
  const TripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(myTripsProvider);
    final today = ref.watch(todayProvider);
    final next = ref.watch(nextTripProvider);
    final later = [
      for (final trip in trips)
        if (trip.bookerGoes && trip.isAhead(today) && trip.booking.id != next?.booking.id) trip,
    ];
    final forOthers = [
      for (final trip in trips)
        if (!trip.bookerGoes && trip.isAhead(today)) trip,
    ];
    final past = [
      for (final trip in trips.reversed)
        if (!trip.booking.isCancelled && !trip.isAhead(today)) trip,
    ];
    final walked = past.where((trip) => trip.booking.bookerWalked).toList();
    final missed = past.where((trip) => !trip.booking.bookerWalked).toList();
    final cancelled = [
      for (final trip in trips.reversed)
        if (trip.booking.isCancelled) trip,
    ];
    final may = ref.watch(guardProvider).can(Permission.bookTreks);

    final rest = [
      if (later.isNotEmpty) ...[
        const SectionTitle('After that'),
        ..._tickets([for (final trip in later) _later(context, trip, today)]),
      ],
      if (forOthers.isNotEmpty) ...[
        const SectionTitle('Booked for others'),
        ..._tickets([for (final trip in forOthers) _later(context, trip, today)]),
      ],
      if (missed.isNotEmpty) ...[
        const SectionTitle('Past dates'),
        ..._tickets([for (final trip in missed) _missed(context, trip)]),
      ],
      if (walked.isNotEmpty) ...[
        const SectionTitle('Walked'),
        ..._tickets([for (final trip in walked) _Walked(trip)]),
      ],
      if (cancelled.isNotEmpty) ...[
        const SectionTitle('Cancelled'),
        ..._tickets([for (final trip in cancelled) _cancelled(context, trip)]),
      ],
    ];

    if (next == null) {
      return TrailPage(
        title: 'My trips',
        children: [
          _NothingAhead(hasPast: past.isNotEmpty, forOthers: forOthers.isNotEmpty),
          ...rest,
        ],
      );
    }
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          TripsHeader(trip: next, today: today),
          SliverPadding(
            padding: Space.pageOf(context)
                .copyWith(bottom: 40 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverList.list(
              children: [
                const SizedBox(height: 22),
                Ascend(child: _mainButton(context, next, today)),
                TripTodo(next),
                ...rest,
                if (may) ...[
                  const SizedBox(height: 32),
                  QuietButton(
                    label: 'Find another trek',
                    icon: Icons.search_rounded,
                    expand: true,
                    onPressed: () => context.go(Routes.explore),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The one thing that matters most on this day.
  Widget _mainButton(BuildContext context, Trip trip, DateTime today) {
    final walking = trip.daysToGo(today) <= 0 && trip.booking.everyoneIn;
    return walking
        ? SunButton(
            label: 'Go to the trail',
            icon: Icons.hiking_rounded,
            onPressed: () => context.go(Routes.trail),
          )
        : SunButton(
            label: 'Open pass',
            icon: Icons.qr_code_2_rounded,
            onPressed: () => context.push(Routes.pass(trip.booking.id)),
          );
  }

  static List<Widget> _tickets(List<Widget> tickets) => [
    for (final (i, ticket) in tickets.indexed)
      Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
        child: Ascend(order: i, child: ticket),
      ),
  ];

  static Widget _later(BuildContext context, Trip trip, DateTime today) => SmallTicket(
    trip: trip,
    state: TicketState.whole,
    when: '${trip.batch.dates}, ${trip.batch.weekdays}',
    news:
        '${Format.capital(whenWords(trip.daysToGo(today)))}, '
        '${trip.bookerGoes ? Format.plural(trip.booking.heads, 'person', 'people') : 'for ${_firstNames(trip.booking)}'}',
    onTap: () => context.push(Routes.pass(trip.booking.id)),
  );

  static String _firstNames(Booking booking) =>
      namesOf([for (final person in booking.people) firstName(person.name)]);

  /// Dates that have gone by without this person on the trail, as far as
  /// anybody has written down.
  static Widget _missed(BuildContext context, Trip trip) {
    final Trip(:booking, :batch) = trip;
    final there = booking.people.where((person) => booking.checkedInIds.contains(person.id));
    return SmallTicket(
      trip: trip,
      state: there.isEmpty ? TicketState.whole : TicketState.used,
      when: '${batch.dates} ${batch.end.year}',
      news: booking.status != BookingStatus.completed
          ? 'Waiting for the organiser to close it'
          : booking.bookerGoes
          ? 'You were not checked in'
          : there.isEmpty
          ? 'For ${_firstNames(booking)}, nobody checked in'
          : '${namesOf([for (final person in there) firstName(person.name)])} went',
      onTap: () => context.push(Routes.pass(booking.id)),
    );
  }

  static Widget _cancelled(BuildContext context, Trip trip) {
    final booking = trip.booking;
    final refund = booking.returnedInr, paid = booking.paidInr;
    return SmallTicket(
      trip: trip,
      state: TicketState.cancelled,
      when: 'Was ${trip.batch.dates}',
      news: refund == 0
          ? 'Nothing of ${Format.inr(paid)} came back'
          : '${Format.inr(refund)} of ${Format.inr(paid)} came back',
      onTap: () => context.push(Routes.pass(booking.id)),
    );
  }
}

/// A trip that is over, with the way to what they wrote about it.
class _Walked extends ConsumerWidget {
  const _Walked(this.trip);

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Trip(:booking, :batch, :trek) = trip;
    final log = ref.watch(logOfTripProvider(booking.id));
    final me = ref.watch(currentUserProvider)?.id;
    final mine = ref
        .watch(reviewsForProvider(trek.id))
        .where((review) => review.authorId == me)
        .firstOrNull;
    final mayReview =
        booking.status == BookingStatus.completed &&
        ref.watch(guardProvider).can(Permission.reviewTreks);
    return SmallTicket(
      trip: trip,
      state: TicketState.used,
      when: '${batch.dates} ${batch.end.year}',
      news: '${Format.days(batch.days)}, ${Format.plural(booking.heads, 'person', 'people')}',
      onTap: () => context.push(Routes.pass(booking.id)),
      links: [
        if (log != null)
          TicketLink(
            icon: Icons.menu_book_outlined,
            label: 'Journal',
            onTap: () => context.push(Routes.journalEntry(log.id)),
          ),
        if (mayReview)
          TicketLink(
            icon: mine == null ? Icons.star_outline_rounded : Icons.star_rounded,
            label: mine == null ? 'Review it' : 'You gave it ${mine.rating}',
            onTap: () => showReviewSheet(context, trek, mine: mine),
          ),
      ],
    );
  }
}

/// No trip to look forward to: says so, and where the next one could come from.
class _NothingAhead extends ConsumerWidget {
  const _NothingAhead({required this.hasPast, required this.forOthers});

  final bool hasPast;

  /// They have booked, but go nowhere themselves.
  final bool forOthers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    if (me == null) {
      return EmptyState(
        title: 'Sign in to see your trips',
        message: 'Your passes, packing lists and groups are kept with your account.',
        action: 'Sign in',
        onAction: () => context.go(Routes.signIn),
      );
    }
    final books = RolePolicy.can(me.role, Permission.bookTreks);
    if (!books && me.role != Role.explorer) {
      return EmptyState(
        title: 'Trips belong to trekkers',
        message: 'You are signed in as ${me.role.withArticle}. What a trekker books shows up here.',
        action: 'Change account',
        onAction: () => showAccountSwitcher(context),
      );
    }
    return EmptyState(
      title: forOthers
          ? 'Nothing booked for yourself'
          : hasPast
          ? 'Nothing booked'
          : 'No trips yet',
      message: me.suspended
          ? 'Your account is paused, so you cannot book for now. You can still look around and '
                'send an SOS.'
          : switch (me.role) {
              Role.explorer =>
                'Find a trek you like, then get trail-ready to book it. Its pass, packing list '
                    'and group will be here.',
              Role.leader =>
                'Trips you book for yourself are here. The batches you lead are in your roster.',
              _ => 'When you book a trek, its pass, packing list and group are here.',
            },
      action: me.suspended ? 'Look at treks' : 'Find a trek',
      onAction: () => context.go(Routes.explore),
    );
  }
}
