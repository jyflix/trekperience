import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/data/fares.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/booking_flow_screen.dart';
import 'package:trekperience/features/booking/pass_picture.dart';
import 'package:trekperience/features/booking/pass_screen.dart';
import 'package:trekperience/features/booking/pass_ticket.dart';
import 'package:trekperience/features/booking/trip_lookup.dart';
import 'package:trekperience/features/booking/trips_screen.dart';

import '../support/app.dart';

const _small = Size(320, 640);

/// Brings more of a page into view.
Future<void> _scroll(WidgetTester tester, double by, {Finder? of}) async {
  final page = of ?? find.byType(Scrollable).first;
  // A last small push, the way a real finger lets drawings know they are seen.
  for (final part in [by - 30, 30.0]) {
    await tester.drag(page, Offset(0, -part), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
  }
  await letSettle(tester, 2);
}

/// What a leader does at the meeting point, on the same phone.
void _checkIn(ProviderContainer container, String bookingId, {int people = 99}) {
  container.read(sessionProvider.notifier).signInAs('u-stanzin');
  final booking = container.read(bookingByIdProvider(bookingId))!;
  for (final person in booking.people.take(people)) {
    container.read(bookingsProvider.notifier).checkIn(bookingId, person.id);
  }
  container.read(sessionProvider.notifier).signInAs('u-ananya');
}

/// Somebody else takes a seat, on their own phone.
void _someoneBooks(ProviderContainer container, String batchId) {
  final bookings = container.read(bookingsProvider.notifier);
  final batch = container.read(batchByIdProvider(batchId))!;
  bookings.state = [
    ...bookings.state,
    Booking(
      id: 'bk-race',
      code: 'TRK-RACE2',
      userId: 'u-sneha',
      trekId: batch.trekId,
      batchId: batchId,
      people: const [Participant(id: 'p-race', name: 'Sneha Pillai', age: 31)],
      extras: const Extras(),
      fare: fareFor(batch, heads: 1),
      status: BookingStatus.confirmed,
      paidWith: 'UPI',
      createdAt: testNow,
    ),
  ];
}

Future<void> _tap(WidgetTester tester, String label, {int wait = 2}) async {
  await tester.tap(find.text(label).last);
  await letSettle(tester, wait);
}

/// Drags the thumb of a slide all the way.
Future<void> _slide(WidgetTester tester) async {
  final slide = find.byType(SlideToConfirm);
  await tester.drag(slide, Offset(tester.getSize(slide).width, 0));
  await tester.pump();
}

void main() {
  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    final tone = dark ? '_dark' : '';
    testWidgets('flow$tone', (tester) async {
      await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: 'ba-brahmatal-20270225'),
        dark: dark,
      );
      await shoot(tester, 'booking_date$tone');
      await _scroll(tester, 420);
      await shoot(tester, 'booking_date_scrolled$tone');
      await tester.tap(find.text('Choose people'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 380));
      await shoot(tester, 'booking_walking$tone');
      await letSettle(tester);
      await shoot(tester, 'booking_people$tone');
      await tester.tap(find.textContaining('Tejas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 620));
      await shoot(tester, 'booking_people_joining$tone');
      await letSettle(tester);
      await _tap(tester, 'Add someone else');
      await shoot(tester, 'booking_person_sheet$tone');
      await tester.tapAt(const Offset(200, 60));
      await letSettle(tester);
      await _tap(tester, 'Choose extras');
      await _tap(tester, 'Rucksack offloading');
      await shoot(tester, 'booking_extras$tone');
      await _scroll(tester, 500);
      await shoot(tester, 'booking_extras_scrolled$tone');
      await _tap(tester, '2 people, with GST');
      await shoot(tester, 'booking_fare_sheet$tone');
      await tester.tapAt(const Offset(200, 60));
      await letSettle(tester);
      await _tap(tester, 'Look it over');
      await shoot(tester, 'booking_pay$tone');
      await _scroll(tester, 560);
      await shoot(tester, 'booking_pay_middle$tone');
      await _scroll(tester, 900);
      await shoot(tester, 'booking_pay_end$tone');
      await _slide(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await shoot(tester, 'booking_paying$tone');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 420));
      await shoot(tester, 'booking_done_rising$tone');
      await letSettle(tester, 3);
      await shoot(tester, 'booking_done$tone');
    });
  }

  testWidgets('small steps', (tester) async {
    await pumpScreen(
      tester,
      const BookingFlowScreen(trekId: 'brahmatal', batchId: 'ba-brahmatal-20270225'),
      size: _small,
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'booking_small_date');
    await _scroll(tester, 620);
    await shoot(tester, 'booking_small_date_scrolled');
    await _tap(tester, 'Choose people');
    await shoot(tester, 'booking_small_people');
    await _tap(tester, 'Add someone else');
    await shoot(tester, 'booking_small_sheet');
    await tester.tapAt(const Offset(200, 20));
    await letSettle(tester);
    await _tap(tester, 'Choose extras');
    await shoot(tester, 'booking_small_extras');
    await _tap(tester, 'Look it over');
    await shoot(tester, 'booking_small_pay');
    await _scroll(tester, 1400);
    await shoot(tester, 'booking_small_pay_scrolled');
    await _slide(tester);
    await letSettle(tester, 3);
    await shoot(tester, 'booking_small_done');
  });

  testWidgets('gates', (tester) async {
    Future<ProviderContainer> gate(String name, String trekId, {String as = 'u-ananya'}) async {
      await pumpScreen(tester, const SizedBox());
      final container = await pumpScreen(tester, BookingFlowScreen(trekId: trekId), as: as);
      await shoot(tester, 'booking_gate_$name');
      return container;
    }

    await gate('explorer', 'brahmatal', as: 'u-ishaan');
    await gate('closed', 'kashmir-great-lakes');
    await _scroll(tester, 400);
    await shoot(tester, 'booking_gate_closed_scrolled');
    await gate('no_dates', 'kedarkantha');
    await gate('suspended', 'brahmatal', as: 'u-pankaj');
    await gate('organiser', 'brahmatal', as: 'u-meera');
    await gate('no_trek', 'nowhere');
  });

  testWidgets('trouble', (tester) async {
    final container = await pumpScreen(
      tester,
      const BookingFlowScreen(trekId: 'rajmachi', batchId: 'ba-rajmachi-20270116'),
    );
    await shoot(tester, 'booking_trouble_last_seat');
    await _tap(tester, 'Choose people');
    await shoot(tester, 'booking_trouble_people');
    await _tap(tester, 'Choose extras');
    await _tap(tester, 'Look it over');
    await _slide(tester);
    _someoneBooks(container, 'ba-rajmachi-20270116');
    await letSettle(tester, 3);
    await shoot(tester, 'booking_trouble_sold_out');
  });

  testWidgets('marigold', (tester) async {
    await pumpScreen(tester, const BookingFlowScreen(trekId: 'guru-shikhar'));
    await shoot(tester, 'booking_marigold_date');
    await _scroll(tester, 300);
    await _tap(tester, '6–7 Feb');
    await _tap(tester, 'Choose people');
    await _tap(tester, 'Choose extras');
    await shoot(tester, 'booking_marigold_extras');
    await _tap(tester, 'Look it over');
    await _slide(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(milliseconds: 700));
    await shoot(tester, 'booking_marigold_falling');
    await letSettle(tester, 8);
    await shoot(tester, 'booking_marigold_done');
  });

  for (final dark in [false, true]) {
    final tone = dark ? '_dark' : '';
    testWidgets('trips$tone', (tester) async {
      await pumpScreen(tester, const TripsScreen(), dark: dark);
      await shoot(tester, 'booking_trips$tone');
      await _scroll(tester, 190);
      await shoot(tester, 'booking_trips_folding$tone');
      await _scroll(tester, 420);
      await shoot(tester, 'booking_trips_later$tone');
      await _scroll(tester, 900);
      await shoot(tester, 'booking_trips_end$tone');
      await _tap(tester, 'Review it');
      await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
      await letSettle(tester, 1);
      await shoot(tester, 'booking_review$tone');
    });

    testWidgets('cancel$tone', (tester) async {
      await pumpScreen(tester, const PassScreen(bookingId: 'bk-12'), dark: dark);
      await _scroll(tester, 620);
      await tester.tap(find.text('Cancel this trip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await shoot(tester, 'booking_cancel_opening$tone');
      await letSettle(tester);
      await shoot(tester, 'booking_cancel$tone');
      await _slide(tester);
      await letSettle(tester, 1);
      await shoot(tester, 'booking_cancel_done$tone');
      await letSettle(tester, 3);
      await shoot(tester, 'booking_cancel_after$tone');
    });
  }

  testWidgets('trips arriving', (tester) async {
    await pumpScreen(tester, const SizedBox());
    await pumpScreen(tester, const TripsScreen(), still: true);
    await shoot(tester, 'booking_trips_still');
  });

  testWidgets('trips others', (tester) async {
    for (final (name, day) in const [('start', 15), ('walking', 17)]) {
      await pumpScreen(tester, const SizedBox());
      final container = await pumpScreen(
        tester,
        const TripsScreen(),
        overrides: [todayProvider.overrideWith(() => _On(DateTime(2027, 1, day)))],
      );
      if (name == 'walking') _checkIn(container, 'bk-6');
      await letSettle(tester);
      await shoot(tester, 'booking_trips_$name');
    }
    for (final (name, who) in const [
      ('explorer', 'u-ishaan'),
      ('organiser', 'u-meera'),
      ('leader', 'u-stanzin'),
      ('suspended', 'u-pankaj'),
    ]) {
      await pumpScreen(tester, const SizedBox());
      await pumpScreen(tester, const TripsScreen(), as: who);
      await shoot(tester, 'booking_trips_$name');
    }
  });

  testWidgets('trips small', (tester) async {
    await pumpScreen(tester, const TripsScreen(), size: _small, textScale: 1.6, still: true);
    await shoot(tester, 'booking_trips_small');
    await _scroll(tester, 400);
    await shoot(tester, 'booking_trips_small_1');
    await _scroll(tester, 500);
    await shoot(tester, 'booking_trips_small_2');
    await _scroll(tester, 500);
    await shoot(tester, 'booking_trips_small_3');
    await _scroll(tester, 900);
    await shoot(tester, 'booking_trips_small_4');
    await _scroll(tester, -1700);
    await _tap(tester, 'Cancel this trip');
    await shoot(tester, 'booking_trips_small_cancel');
  });

  testWidgets('pass', (tester) async {
    final container = await pumpScreen(tester, const PassScreen(bookingId: 'bk-6'));
    await shoot(tester, 'booking_pass');
    await tester.tap(find.text('Show the code'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await shoot(tester, 'booking_pass_turning');
    await letSettle(tester);
    await shoot(tester, 'booking_pass_back');
    _checkIn(container, 'bk-6');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await shoot(tester, 'booking_pass_ticked');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 250));
    await shoot(tester, 'booking_pass_stamping');
    await tester.pump(const Duration(milliseconds: 220));
    await shoot(tester, 'booking_pass_struck');
    await letSettle(tester);
    await shoot(tester, 'booking_pass_stamped');
    await _scroll(tester, 560);
    await shoot(tester, 'booking_pass_scrolled');
  });

  testWidgets('pass dark', (tester) async {
    final container = await pumpScreen(tester, const PassScreen(bookingId: 'bk-6'), dark: true);
    await shoot(tester, 'booking_pass_dark');
    await tester.drag(find.byType(PassTicket), const Offset(110, 0));
    await tester.pump();
    await shoot(tester, 'booking_pass_dark_drag');
    await tester.tap(find.text('Show the code'));
    await letSettle(tester);
    await shoot(tester, 'booking_pass_dark_back');
    _checkIn(container, 'bk-6', people: 1);
    await letSettle(tester, 4);
    await shoot(tester, 'booking_pass_dark_stamped');
    await _scroll(tester, 560);
    await shoot(tester, 'booking_pass_dark_scrolled');
  });

  testWidgets('pass small', (tester) async {
    await pumpScreen(
      tester,
      const PassScreen(bookingId: 'bk-6'),
      size: _small,
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'booking_pass_small');
    await tester.tap(find.text('Show the code'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await shoot(tester, 'booking_pass_small_fade');
    await letSettle(tester);
    await shoot(tester, 'booking_pass_small_back');
    await _scroll(tester, 420);
    await shoot(tester, 'booking_pass_small_scrolled');
  });

  testWidgets('pass arriving', (tester) async {
    await pumpScreen(tester, const SizedBox());
    await pumpScreen(tester, const PassScreen(bookingId: 'bk-13'));
    await shoot(tester, 'booking_pass_cancelled');
    await tester.tap(find.text('Turn it over'));
    await letSettle(tester);
    await shoot(tester, 'booking_pass_cancelled_back');
  });

  testWidgets('pass others', (tester) async {
    await pumpScreen(tester, const PassScreen(bookingId: 'bk-6'), as: 'u-rahul');
    await shoot(tester, 'booking_pass_not_yours');
    await pumpScreen(tester, const PassScreen(bookingId: 'bk-10'));
    await shoot(tester, 'booking_pass_past');
  });

  testWidgets('pass picture', (tester) async {
    await pumpScreen(
      tester,
      SingleChildScrollView(
        child: Consumer(builder: (_, ref, _) => PassPicture(ref.watch(tripByIdProvider('bk-6'))!)),
      ),
      size: const Size(PassPicture.width, 640),
    );
    await shoot(tester, 'booking_pass_picture');
  });
}

/// A day further on, in a world that was made on [testNow].
class _On extends TodayNotifier {
  _On(this.day);

  final DateTime day;

  @override
  DateTime build() => day;
}
