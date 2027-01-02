import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/util/format.dart';
import 'package:trekperience/data/fares.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/batch_room_screen.dart';
import 'package:trekperience/features/booking/booking_done.dart';
import 'package:trekperience/features/booking/booking_draft.dart';
import 'package:trekperience/features/booking/booking_flow_screen.dart';
import 'package:trekperience/features/booking/pass_screen.dart';
import 'package:trekperience/features/booking/pass_ticket.dart';
import 'package:trekperience/features/booking/people_step.dart';
import 'package:trekperience/features/booking/split_words.dart';
import 'package:trekperience/features/booking/ticket_paper.dart';
import 'package:trekperience/features/booking/ticket_stamp.dart';
import 'package:trekperience/features/booking/trip_lookup.dart';
import 'package:trekperience/features/booking/trips_screen.dart';
import 'package:trekperience/features/organiser/bookings_desk_screen.dart';
import 'package:trekperience/features/organiser/desk_ticket.dart';
import 'package:trekperience/features/trek/trek_dock.dart';

import '../support/whole_app.dart';

/// Ananya's next trip, with Tejas, led by Stanzin.
const _trip = 'bk-6', _batch = 'ba-brahmatal-20270115';

/// Another Brahmatal batch nobody here has booked.
const _free = 'ba-brahmatal-20270225';

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await letSettle(tester, 1);
  await tester.tap(target);
  await letSettle(tester);
}

Future<void> _see(WidgetTester tester, Finder target) async {
  // The steps of a booking lie side by side, so the first list may not be ours.
  final list = find
      .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
      .hitTestable();
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 250, scrollable: list.first);
  }
  await tester.ensureVisible(target.first);
  await letSettle(tester, 1);
}

Future<void> _slide(WidgetTester tester) async {
  final slide = find.byType(SlideToConfirm);
  await tester.ensureVisible(slide);
  await letSettle(tester, 1);
  await tester.drag(slide, Offset(tester.getSize(slide).width, 0));
  await letSettle(tester, 3);
}

/// A page on its own, for a test that changes what is behind it.
Widget _app(Widget page) => MaterialApp(theme: TrailTheme.day, home: page);

Booking _bookFriends(ProviderContainer container, String batchId) => container
    .read(bookingsProvider.notifier)
    .book(
      batchId: batchId,
      people: const [
        Participant(name: 'Norbu Dolma', age: 30),
        Participant(name: 'Tashi', age: 31),
      ],
    );

/// Pauses the account of whoever sells [batchId], and comes back as [me].
String _pauseOrganiser(ProviderContainer container, String batchId, {String me = 'u-ananya'}) {
  final organiser = container.read(
    userByIdProvider(container.read(batchByIdProvider(batchId))!.organiserId),
  )!;
  container.read(sessionProvider.notifier).signInAs('u-kabir');
  container.read(usersProvider.notifier).setSuspended(organiser.id, true, reason: 'Not real');
  container.read(sessionProvider.notifier).signInAs(me);
  return organiser.company!;
}

void main() {
  setUpAll(loadFonts);

  group('the draft', () {
    testWidgets('rented gear goes off the bill with the month that called for it', (tester) async {
      final container = await pumpScreen(tester, const SizedBox());
      final trek = container.read(liveTreksProvider).firstWhere((trek) => trek.id == 'har-ki-dun');
      final open = container.read(openBatchesForProvider(trek.id));
      final april = open.firstWhere((batch) => batch.start.month == 4);
      final june = open.firstWhere((batch) => batch.start.month == 6);
      await pumpScreen(tester, const SizedBox());
      final flow = await pumpScreen(tester, BookingFlowScreen(trekId: trek.id, batchId: april.id));
      final draft = flow.read(bookingDraftProvider(trek.id).notifier);
      draft.setExtras(const Extras(gearIds: {'microspikes', 'poles'}));
      draft.pickBatch(june.id);
      expect(flow.read(bookingDraftProvider(trek.id)).extras.gearIds, {'poles'});
      await letSettle(tester);
      await _tap(tester, 'Choose people');
      await _tap(tester, 'Choose extras');
      final gone = find.textContaining('off the bill: Microspikes');
      await _see(tester, gone);
      expect(gone, findsOneWidget);

      // And back again with the old dates.
      draft.pickBatch(april.id);
      expect(flow.read(bookingDraftProvider(trek.id)).extras.gearIds, {'poles', 'microspikes'});
      await letSettle(tester);
      expect(gone, findsNothing);
    });

    testWidgets('a dearer and a cheaper date cost what they say, extras included', (tester) async {
      final container = await pumpScreen(tester, const SizedBox(), as: 'u-stanzin');
      final trek = container
          .read(liveTreksProvider)
          .map((trek) => container.read(openBatchesForProvider(trek.id)))
          .firstWhere(
            (batches) =>
                {for (final batch in batches) batch.priceInr}.length > 1 &&
                batches.every((batch) => batch.leaderId != 'u-stanzin'),
          );
      final byPrice = [...trek]..sort((a, b) => a.priceInr.compareTo(b.priceInr));
      final id = trek.first.trekId;
      final draft = container.read(bookingDraftProvider(id).notifier)
        ..setMe(age: 30)
        ..add(const Participant(name: 'Norbu Dolma', age: 30))
        ..setExtras(const Extras(offloading: true, transport: true));
      for (final batch in [byPrice.first, byPrice.last, byPrice.first]) {
        draft.pickBatch(batch.id);
        final before = 2 * (batch.priceInr + 1200 + 350 * batch.days);
        final chosen = container.read(draftBatchProvider(id))!;
        final extras = container.read(bookingDraftProvider(id)).extras;
        final people = container.read(draftPeopleProvider(id));
        expect(
          fareFor(chosen, heads: people.length, extras: extras).total,
          before + (before * 5 + 50) ~/ 100,
        );
      }
      final paid = container
          .read(bookingsProvider.notifier)
          .book(
            batchId: container.read(draftBatchProvider(id))!.id,
            people: container.read(draftPeopleProvider(id)),
            extras: container.read(bookingDraftProvider(id)).extras,
          );
      final before = 2 * (byPrice.first.priceInr + 1200 + 350 * byPrice.first.days);
      expect(paid.fare.total, before + (before * 5 + 50) ~/ 100);
    });

    testWidgets('a leader is no walker on their own batch', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: _batch),
        as: 'u-stanzin',
      );
      expect(find.textContaining('You lead this batch'), findsWidgets);
      expect(find.textContaining('You lead another batch then, 15–19 Jan'), findsNothing);
      expect(container.read(draftPeopleProvider('brahmatal')), isEmpty);
      await _tap(tester, 'Choose people');
      expect(find.text('Add someone'), findsWidgets);
      expect(find.text('Add yourself'), findsNothing);
    });

    testWidgets('counts only the people who need a seat against the seats left', (tester) async {
      const trek = 'rajmachi', last = 'ba-rajmachi-20270116';
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: trek, batchId: last),
      );
      expect(container.read(seatsLeftProvider(last)), 1);
      final draft = container.read(bookingDraftProvider(trek).notifier)
        ..add(const Participant(name: 'Norbu Dolma', age: 30));
      await letSettle(tester);
      expect(find.textContaining('Not enough seats for both'), findsWidgets);
      draft.setComing(coming: false);
      await letSettle(tester);
      expect(find.textContaining('Not enough seats'), findsNothing);
    });

    testWidgets('the price is read out for one person before anybody is chosen', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: _batch),
      );
      expect(container.read(draftPeopleProvider('brahmatal')), isEmpty);
      expect(find.bySemanticsLabel(RegExp('0 people')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('₹8,925 a person with GST')), findsOneWidget);
    });

    test('offers a group price only where the group would fit', () {
      expect(groupWords(2, seatsLeft: 2), isNull);
      expect(groupWords(2, seatsLeft: 3), isNull);
      expect(groupWords(2, seatsLeft: 4), contains('Two more people'));
      expect(groupWords(3, seatsLeft: 4), contains('One more person'));
      expect(groupWords(4, seatsLeft: 5), 'You get 5% off the trek as a group of 4.');
    });
  });

  group('companions', () {
    testWidgets('are people who have walked with you and have no seat here yet', (tester) async {
      await pumpScreen(tester, const BookingFlowScreen(trekId: 'brahmatal', batchId: _batch));
      await _tap(tester, 'Choose people');
      expect(find.text('Trekked with you before'), findsNothing);

      await pumpScreen(tester, const SizedBox());
      await pumpScreen(tester, const BookingFlowScreen(trekId: 'brahmatal', batchId: _free));
      await _tap(tester, 'Choose people');
      expect(find.text('Trekked with you before'), findsOneWidget);
      expect(find.textContaining('Tejas'), findsOneWidget);
    });

    testWidgets('with the same name and age are asked about before they pay twice', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: _batch),
      );
      container
          .read(bookingDraftProvider('brahmatal').notifier)
          .add(const Participant(name: 'Tejas Deshmukh', age: 25, phone: '+91 90000 00000'));
      await letSettle(tester);
      await _tap(tester, 'Choose people');
      expect(
        find.textContaining('Tejas Deshmukh, 25, already has a seat on these dates'),
        findsOneWidget,
      );
      expect(find.text('Choose extras'), findsNothing);
      await _tap(tester, 'It is somebody else');
      await _tap(tester, 'Choose extras');
      await _tap(tester, 'Look it over');
      await _slide(tester);
      expect(container.read(myPeopleOnProvider(_batch)), hasLength(3));
    });

    testWidgets('a child brings a word of advice, and their health goes to the leader', (
      tester,
    ) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: _free),
      );
      await _tap(tester, 'Choose people');
      await _tap(tester, 'Add someone else');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Ira Deshmukh');
      await tester.enterText(fields.at(1), '5');
      await letSettle(tester, 1);
      expect(find.textContaining('ask the organiser first'), findsOneWidget);
      await _tap(tester, 'Add health, or whom to call');
      await tester.enterText(find.widgetWithText(Entry, 'Health'), 'Travel sickness');
      await tester.enterText(find.widgetWithText(Entry, 'Whom to call'), 'Sana Deshmukh');
      await letSettle(tester, 1);
      await _tap(tester, 'Add to the booking');
      // A name without a number calls nobody.
      expect(find.text('Add their number too.'), findsOneWidget);
      await tester.enterText(fields.last, '9876543210');
      await _tap(tester, 'Add to the booking');
      final ira = container.read(bookingDraftProvider('brahmatal')).others.single;
      expect(ira.healthNote, 'Travel sickness');
      expect(ira.emergency!.name, 'Sana Deshmukh');
    });

    testWidgets('who rents boots is asked for a size, not for 30 km', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: _free),
      );
      container
          .read(bookingDraftProvider('brahmatal').notifier)
          .setExtras(const Extras(gearIds: {'boots'}));
      await _tap(tester, 'Choose people');
      await _tap(tester, 'Choose extras');
      expect(find.textContaining('30 km'), findsNothing);
      await _see(tester, find.textContaining('your size in the batch room'));
    });
  });

  group('booked for others', () {
    testWidgets('the trek page and My trips do not say that you are going', (tester) async {
      const batch = 'ba-saddle-peak-20270123';
      final container = await pumpScreen(tester, const SizedBox());
      final trek = container.read(liveTreksProvider).firstWhere((trek) => trek.id == 'saddle-peak');
      if (container.read(seatsLeftProvider(batch)) < 2) {
        // Keeps the test about the words when the seed changes.
        container.read(batchesProvider.notifier).state = [
          for (final one in container.read(batchesProvider))
            one.id == batch ? one.copyWith(capacity: one.capacity + 2) : one,
        ];
      }
      final booking = _bookFriends(container, batch);
      expect(container.read(nextTripProvider)!.booking.id, _trip);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(Scaffold(body: TrekDock(trek: trek))),
        ),
      );
      await letSettle(tester, 1);
      expect(find.text('You are going'), findsNothing);
      expect(find.text('Booked for 2 others'), findsOneWidget);

      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: _app(const TripsScreen())),
      );
      await letSettle(tester);
      await _see(tester, find.text('Booked for others'));
      expect(find.textContaining('for Norbu and Tashi'), findsOneWidget);
      expect(container.read(bookingByIdProvider(booking.id))!.bookerGoes, isFalse);
    });
  });

  group('past trips', () {
    testWidgets('only those somebody was on count as walked', (tester) async {
      final container = await pumpScreen(tester, const TripsScreen());
      // Three weeks later nobody has closed the batch.
      container.read(batchesProvider.notifier).state = [
        for (final batch in container.read(batchesProvider))
          batch.id == _batch ? batch.copyWith(start: testNow.plusDays(-21)) : batch,
      ];
      await letSettle(tester);
      await _see(tester, find.text('Past dates'));
      expect(find.text('Waiting for the organiser to close it'), findsOneWidget);
      await _see(tester, find.text('Walked'));
      expect(
        tester.getTopLeft(find.text('Waiting for the organiser to close it')).dy,
        lessThan(tester.getTopLeft(find.text('Walked')).dy),
      );
    });

    testWidgets('a batch that went without them says so', (tester) async {
      final container = await pumpScreen(tester, const TripsScreen());
      container
          .read(bookingsProvider.notifier)
          .completeAll(container.read(batchByIdProvider(_batch))!);
      await letSettle(tester);
      await _see(tester, find.text('You were not checked in'));
      expect(find.text('Past dates'), findsOneWidget);
    });
  });

  group('while the organiser is paused', () {
    testWidgets('the pass says that all of it comes back, and all of it does', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      final paid = container.read(bookingByIdProvider(_trip))!.fare.total;
      expect(find.textContaining('has stopped selling seats'), findsNothing);
      final company = _pauseOrganiser(container, _batch);
      await letSettle(tester);
      await _see(tester, find.text('$company has stopped selling seats'));
      expect(find.textContaining('all ${Format.inr(paid)} comes back'), findsOneWidget);
      await _see(tester, find.text('Cancel this trip'));
      await _tap(tester, 'Cancel this trip');
      // The batch is six days off, so the steps would give nothing.
      expect(find.textContaining('That is all you paid, because $company'), findsOneWidget);
      await _slide(tester);
      // The row that asked for it is gone by now.
      expect(find.text('Cancel this trip'), findsNothing);
      expect(find.textContaining('Cancelled. ${Format.inr(paid)} goes back by'), findsOneWidget);
      final after = container.read(bookingByIdProvider(_trip))!;
      expect(after.returnedInr, paid);
      await _see(tester, find.text('${Format.inr(paid)} came back'));
      await _see(tester, find.textContaining('$company had stopped selling seats'));
    });

    testWidgets('My trips says so, and stops when they are back', (tester) async {
      final container = await pumpScreen(tester, const TripsScreen(), size: const Size(390, 2400));
      final paid = Format.inr(container.read(bookingByIdProvider(_trip))!.fare.total);
      expect(find.text('Too close to the start for a refund'), findsOneWidget);
      final company = _pauseOrganiser(container, _batch);
      await letSettle(tester);
      expect(find.text('$company has stopped selling seats'), findsOneWidget);
      expect(find.text('For now all $paid comes back'), findsOneWidget);
      container.read(sessionProvider.notifier).signInAs('u-kabir');
      container.read(usersProvider.notifier).setSuspended('u-meera', false);
      container.read(sessionProvider.notifier).signInAs('u-ananya');
      await letSettle(tester);
      expect(find.text('Too close to the start for a refund'), findsOneWidget);
    });
  });

  group('changing who is coming', () {
    testWidgets('whoever booked for others takes a seat themselves', (tester) async {
      final container = await pumpScreen(tester, const SizedBox());
      final booking = _bookFriends(container, _free);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(PassScreen(bookingId: booking.id)),
        ),
      );
      await letSettle(tester, 3);
      await _see(tester, find.text('Change who is coming'));
      await _tap(tester, 'Change who is coming');
      await _tap(tester, 'Norbu Dolma');
      await _tap(tester, 'I take the seat myself');
      await tester.enterText(find.byType(TextField), '31');
      await _tap(tester, 'Put me on the pass');
      final after = container.read(bookingByIdProvider(booking.id))!;
      expect([for (final person in after.people) person.name], ['Ananya Deshmukh', 'Tashi']);
      expect(after.bookerGoes, isTrue);
    });

    testWidgets('the stamp counts only those who still come', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      final people = container.read(bookingByIdProvider(_trip))!.people;
      container.read(sessionProvider.notifier).signInAs('u-stanzin');
      container.read(bookingsProvider.notifier).checkIn(_trip, people.first.id);
      container.read(sessionProvider.notifier).signInAs('u-ananya');
      await letSettle(tester, 4);
      expect(tester.widget<TicketStamp>(find.byType(TicketStamp)).title, '1 of 2 in');
      container.read(bookingsProvider.notifier).giveUpSeat(_trip, people.last.id);
      await letSettle(tester, 4);
      expect(tester.widget<TicketStamp>(find.byType(TicketStamp)).title, isNot('1 of 2 in'));
    });

    testWidgets('one seat is given up from the pass, for its share of the money', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      final before = container.read(bookingByIdProvider(_trip))!;
      final share = before.fare.shareOf(2).total;
      final due = RefundPolicy.refundFor(
        share,
        container.read(batchByIdProvider(_batch))!.start,
        testNow,
      );
      await _see(tester, find.text('Change who is coming'));
      await _tap(tester, 'Change who is coming');
      await _tap(tester, 'Tejas Deshmukh');
      await _tap(tester, 'Give up this seat');
      expect(find.textContaining('comes back'), findsWidgets);
      await _slide(tester);
      expect(find.textContaining('The seat is given up.'), findsOneWidget);
      final after = container.read(bookingByIdProvider(_trip))!;
      expect(after.people.single.name, 'Ananya Deshmukh');
      expect(after.former.single.refundInr, due);
      expect(after.isCancelled, isFalse);
    });

    testWidgets('a name is replaced without paying again', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      final paid = container.read(bookingByIdProvider(_trip))!.fare.total;
      await _see(tester, find.text('Change who is coming'));
      await _tap(tester, 'Change who is coming');
      await _tap(tester, 'Tejas Deshmukh');
      await _tap(tester, 'Somebody else takes the seat');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Kabir Shah');
      await tester.enterText(fields.at(1), '33');
      await tester.enterText(fields.at(2), '9876543210');
      await _tap(tester, 'Put them on the pass');
      final after = container.read(bookingByIdProvider(_trip))!;
      expect([for (final person in after.people) person.name], ['Ananya Deshmukh', 'Kabir Shah']);
      expect(after.fare.total, paid);
    });

    testWidgets('a cancelled booking keeps its bills, and says what is open', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      final booking = container.read(bookingByIdProvider(_trip))!;
      final open = openIn(booking, container.read(expensesForProvider(_trip)));
      expect(open, greaterThan(0));
      await _see(tester, find.text('Cancel this trip'));
      await _tap(tester, 'Cancel this trip');
      expect(
        find.textContaining('${Format.inr(open)} is still open in your shared bills'),
        findsOneWidget,
      );
      expect(find.textContaining('cancels it for both of you'), findsOneWidget);
      await _slide(tester);
      await _see(tester, find.text('Shared bills'));
      await _tap(tester, 'Shared bills');
      expect(pushed.last, Routes.split(_trip));
    });
  });

  testWidgets('a half-written message waits in the room', (tester) async {
    final container = await pumpScreen(tester, const BatchRoomScreen(batchId: _batch));
    await tester.enterText(find.byType(TextField), 'Who has a spare');
    await letSettle(tester, 1);
    Widget room(Widget child) =>
        UncontrolledProviderScope(container: container, child: _app(child));
    await tester.pumpWidget(room(const SizedBox()));
    await tester.pumpWidget(room(const BatchRoomScreen(batchId: _batch)));
    await letSettle(tester);
    expect(find.text('Who has a spare'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await letSettle(tester, 1);
    await tester.pumpWidget(room(const SizedBox()));
    await tester.pumpWidget(room(const BatchRoomScreen(batchId: _batch)));
    await letSettle(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  test('the desk of the organiser names the sums that are on the pass', () {
    Booking gone(int first, int last) => Booking(
      id: 'bk-x',
      code: 'TKX',
      trekId: 'brahmatal',
      batchId: _batch,
      userId: 'u-ananya',
      people: const [Participant(id: 'bk-x-1', name: 'Ananya', age: 30, isSelf: true)],
      fare: const Fare(base: 10000, extras: 0, discount: 0, gst: 500),
      status: BookingStatus.cancelled,
      createdAt: testNow,
      paidWith: 'UPI',
      refundInr: last,
      former: [
        FormerSeat(
          person: const Participant(id: 'bk-x-2', name: 'Tejas', age: 31),
          at: testNow,
          fare: const Fare(base: 10000, extras: 0, discount: 0, gst: 500),
          refundInr: first,
        ),
      ],
    );
    expect(standingOf(gone(0, 0)).$2, 'Cancelled, nothing back');
    expect(standingOf(gone(7350, 4200)).$2, 'Cancelled, ₹11,550 back');
    expect(standingOf(gone(10500, 10500)).$2, 'Cancelled, all of it back');
  });

  testWidgets('the room asks for a message in words that fit', (tester) async {
    for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(320, 640), 2.0)]) {
      await pumpScreen(
        tester,
        const BatchRoomScreen(batchId: _batch),
        size: size,
        textScale: scale,
      );
      final hint = tester.widget<TextField>(find.byType(TextField)).decoration!.hintText!;
      expect(hint, scale == 1 ? 'Write to the group' : startsWith('Write'));
      final shown = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(hint), matching: find.byType(RichText)),
      );
      expect(shown.didExceedMaxLines, isFalse, reason: '"$hint" is cut off at $scale');
    }
  });

  for (final (size, letters) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(360, 640), 1.3),
    (Size(360, 740), 1.0),
    (Size(390, 844), 2.0),
  ]) {
    testWidgets('the room fits above the keyboard on $size with letters of $letters', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const BatchRoomScreen(batchId: _batch),
        size: size,
        textScale: letters,
      );
      // The note of the leader lies open when they begin to write.
      final note = find.bySemanticsLabel(RegExp('^Pinned'));
      if (note.evaluate().isNotEmpty) await tester.tap(note.first, warnIfMissed: false);
      await letSettle(tester, 1);
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = FakeViewPadding(bottom: 300 * tester.view.devicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await letSettle(tester, 1);
      await tester.enterText(find.byType(TextField), 'One\nTwo\nThree\nFour\nFive\nSix');
      await letSettle(tester, 1);
      // Anything too tall would have thrown by now.
      final keyboard = size.height - 300, box = tester.getRect(find.byType(TextField));
      expect(box.bottom, lessThanOrEqualTo(keyboard));
      expect(box.top, greaterThan(keyboard * .3), reason: 'Above it is the room itself');
      expect(find.text('Brahmatal').hitTestable(), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('extras for friends are not said to be for you', (tester) async {
    final container = await pumpScreen(
      tester,
      const BookingFlowScreen(trekId: 'brahmatal', batchId: _free),
    );
    final draft = container.read(bookingDraftProvider('brahmatal').notifier);
    draft
      ..setComing(coming: false)
      ..add(const Participant(name: 'Norbu Dolma', age: 30));
    await letSettle(tester);
    await _tap(tester, 'Choose people');
    await _tap(tester, 'Choose extras');
    expect(find.textContaining('For you'), findsNothing);
    expect(find.textContaining('For Norbu'), findsWidgets);
    draft.add(const Participant(name: 'Tashi', age: 31));
    await letSettle(tester);
    expect(find.textContaining('both of them'), findsOneWidget);
  });

  testWidgets('whoever books only for others is not asked to pack', (tester) async {
    final container = await pumpScreen(tester, const SizedBox());
    Future<void> done(Booking booking) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(
            BookingDone(container.read(tripByIdProvider(booking.id))!, key: ValueKey(booking.id)),
          ),
        ),
      );
      await letSettle(tester, 4);
    }

    await done(_bookFriends(container, _free));
    expect(find.text('Pack for it'), findsNothing);
    await done(container.read(bookingByIdProvider(_trip))!);
    expect(find.text('Pack for it'), findsOneWidget);
  });

  testWidgets('the paper of a pass shines gold where the light falls, and only there', (
    tester,
  ) async {
    final light = ValueNotifier<double>(-1);
    addTearDown(light.dispose);
    final paper = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: TrailTheme.day,
        home: RepaintBoundary(
          key: paper,
          child: TicketPaper(stub: 120, light: light, child: const SizedBox.expand()),
        ),
      ),
    );

    /// How many points shine on the left and on the right half.
    Future<(int, int)> gold() async {
      await tester.pump();
      var left = 0, right = 0;
      await tester.runAsync(() async {
        final image = await (paper.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
        final seen = (await image.toByteData())!.buffer.asUint8List();
        for (var i = 0; i < seen.length; i += 4) {
          if (seen[i + 3] < 255 || seen[i] - seen[i + 2] < 60) continue;
          i ~/ 4 % image.width < image.width / 2 ? left++ : right++;
        }
        image.dispose();
      });
      return (left, right);
    }

    expect(await gold(), (0, 0), reason: 'the light misses it');
    light.value = .1;
    final (left, right) = await gold();
    expect(left, greaterThan(300));
    expect(right, lessThan(left / 4));
  });

  testWidgets('the pass shows all of the meeting place in large letters', (tester) async {
    final container = await pumpScreen(
      tester,
      const PassScreen(bookingId: 'bk-12'),
      size: const Size(320, 640),
      textScale: 1.6,
    );
    final place = container.read(tripByIdProvider('bk-12'))!.batch.meetingPoint;
    final shown = tester
        .widgetList<RichText>(
          find.descendant(of: find.byType(PassScreen), matching: find.byType(RichText)),
        )
        .where((text) => text.text.toPlainText().startsWith(place.substring(0, 9)));
    expect(shown, isNotEmpty);
    for (final text in shown) {
      expect(text.maxLines, isNull);
      expect(text.textScaler.scale(10), greaterThanOrEqualTo(15.9));
    }
  });

  testWidgets('a pass that lies open grows with the letters', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya');
    await letSettle(tester, 3);
    double height() => tester.getSize(find.byType(PassTicket)).height;

    await app.go(Routes.pass(_trip));
    final before = height();
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    await letSettle(tester, 1);
    final grown = height();
    expect(grown, greaterThan(before + 40));

    await app.go(Routes.trips);
    await app.go(Routes.pass(_trip));
    expect(grown, height(), reason: 'as high as one that is opened now');
  });

  testWidgets('the gate shows the same four steps as everywhere', (tester) async {
    await pumpScreen(tester, const BookingFlowScreen(trekId: 'brahmatal'), as: 'u-ishaan');
    await letSettle(tester);
    expect(find.text('Promise'), findsOneWidget);
    expect(find.text('Photo ID'), findsNothing);
  });

  testWidgets('an organiser says why, and whoever booked can read it', (tester) async {
    final container = await pumpScreen(
      tester,
      const BookingsDeskScreen(),
      as: 'u-meera',
      size: const Size(390, 1600),
    );
    await tester.enterText(
      find.byType(TextField).first,
      container.read(bookingByIdProvider(_trip))!.code,
    );
    await letSettle(tester);
    await tester.tap(find.byType(DeskTicket));
    await letSettle(tester);
    await _tap(tester, 'Cancel it');
    await tester.enterText(find.byType(TextField).last, 'The bridge at Lohajung is out.');
    await letSettle(tester, 1);
    await _slide(tester);
    final booking = container.read(bookingByIdProvider(_trip))!;
    expect(booking.cancelReason, contains('The bridge at Lohajung is out'));
    expect(booking.cancelledByOther, isTrue);

    container.read(sessionProvider.notifier).signInAs(booking.userId);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(PassScreen(bookingId: booking.id)),
      ),
    );
    await letSettle(tester, 3);
    await _see(tester, find.textContaining('The bridge at Lohajung is out'));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(BatchRoomScreen(batchId: booking.batchId)),
      ),
    );
    await letSettle(tester, 3);
    expect(find.text('Your booking was cancelled'), findsOneWidget);
  });
}
