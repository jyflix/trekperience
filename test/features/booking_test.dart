import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/data/fares.dart';
import 'package:trekperience/data/gear_for.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/batch_room_screen.dart';
import 'package:trekperience/features/booking/booking_draft.dart';
import 'package:trekperience/features/booking/booking_flow_screen.dart';
import 'package:trekperience/features/booking/fare_lines.dart';
import 'package:trekperience/features/booking/pass_qr.dart';
import 'package:trekperience/features/booking/pass_screen.dart';
import 'package:trekperience/features/booking/refund_slope.dart';
import 'package:trekperience/features/booking/room_words.dart';
import 'package:trekperience/features/booking/split_screen.dart';
import 'package:trekperience/features/booking/split_words.dart';
import 'package:trekperience/features/booking/ticket_stamp.dart';
import 'package:trekperience/features/booking/trip_lookup.dart';
import 'package:trekperience/features/booking/trips_screen.dart';

import '../support/app.dart';

const _small = Size(320, 640);

/// Ananya's next trip, with Tejas, led by Stanzin.
const _trip = 'bk-6', _batch = 'ba-brahmatal-20270115';

/// Ananya's trip after that one, alone.
const _later = 'bk-12';

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await letSettle(tester, 1);
  await tester.tap(target);
  await letSettle(tester);
}

Future<void> _slide(WidgetTester tester) async {
  final slide = find.byType(SlideToConfirm);
  await tester.drag(slide, Offset(tester.getSize(slide).width, 0));
  await tester.pump();
}

/// Somebody else takes the seats, on their own phone.
void _someoneBooks(ProviderContainer container, String batchId, {int heads = 1}) {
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
      people: [
        for (var i = 0; i < heads; i++) Participant(id: 'p-race-$i', name: 'Friend $i', age: 31),
      ],
      extras: const Extras(),
      fare: fareFor(batch, heads: heads),
      status: BookingStatus.confirmed,
      paidWith: 'UPI',
      createdAt: testNow,
    ),
  ];
}

/// What the leader does at the meeting point, on the same phone.
void _checkIn(ProviderContainer container) {
  container.read(sessionProvider.notifier).signInAs('u-stanzin');
  for (final person in container.read(bookingByIdProvider(_trip))!.people) {
    container.read(bookingsProvider.notifier).checkIn(_trip, person.id);
  }
  container.read(sessionProvider.notifier).signInAs('u-ananya');
}

void main() {
  setUpAll(loadFonts);

  group('booking', () {
    testWidgets('from a date to a confirmed booking and its pass', (tester) async {
      const batchId = 'ba-brahmatal-20270225';
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: batchId),
      );
      final before = container.read(myBookingsProvider).length;
      await _tap(tester, 'Choose people');
      await tester.tap(find.textContaining('Tejas'));
      await letSettle(tester);
      await _tap(tester, 'Choose extras');
      await _tap(tester, 'Rucksack offloading');
      await _tap(tester, 'Look it over');
      expect(find.text('Demo payment. No money moves.'), findsOneWidget);
      await _slide(tester);
      await letSettle(tester, 4);

      expect(find.text('Booked'), findsOneWidget);
      final mine = container.read(myBookingsProvider);
      expect(mine, hasLength(before + 1));
      final booking = mine.firstWhere((b) => b.batchId == batchId);
      final batch = container.read(batchByIdProvider(batchId))!;
      expect(booking.status, BookingStatus.confirmed);
      expect(
        [for (final person in booking.people) person.name],
        ['Ananya Deshmukh', 'Tejas Deshmukh'],
      );
      expect(booking.fare, fareFor(batch, heads: 2, extras: const Extras(offloading: true)));
      expect(find.text(booking.code), findsWidgets);

      await _tap(tester, 'Open pass');
      expect(pushed.last, Routes.pass(booking.id));
    });

    testWidgets('going back keeps what was chosen', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: 'ba-brahmatal-20270225'),
      );
      await _tap(tester, 'Choose people');
      await tester.tap(find.textContaining('Tejas'));
      await letSettle(tester);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await letSettle(tester);
      expect(find.text('Choose people'), findsOneWidget);
      expect(
        container.read(bookingDraftProvider('brahmatal')).others.single.name,
        contains('Tejas'),
      );
    });

    testWidgets('says so when the last seat goes while they pay', (tester) async {
      const batchId = 'ba-rajmachi-20270116';
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'rajmachi', batchId: batchId),
      );
      expect(container.read(seatsLeftProvider(batchId)), 1);
      final before = container.read(myBookingsProvider).length;
      await _tap(tester, 'Choose people');
      await _tap(tester, 'Choose extras');
      await _tap(tester, 'Look it over');
      await _slide(tester);
      _someoneBooks(container, batchId);
      await letSettle(tester, 4);

      expect(find.textContaining('Nothing was paid.'), findsOneWidget);
      expect(find.text('When do you want to go?'), findsOneWidget);
      expect(container.read(myBookingsProvider), hasLength(before));
    });

    testWidgets('a batch without seats cannot be picked', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'rajmachi', batchId: 'ba-rajmachi-20270220'),
      );
      expect(container.read(draftBatchProvider('rajmachi')), isNull);
      expect(find.text('Pick a date'), findsOneWidget);
    });

    testWidgets('everybody who cannot book hears why', (tester) async {
      for (final (trekId, who, title) in const [
        ('brahmatal', 'u-ishaan', 'Get trail-ready first'),
        ('kashmir-great-lakes', 'u-ananya', 'Kashmir Great Lakes is closed'),
        ('brahmatal', 'u-pankaj', 'Your account is paused'),
        ('brahmatal', 'u-meera', 'Booking is for trekkers'),
        ('kedarkantha', 'u-ananya', 'No dates for Kedarkantha'),
        ('nowhere', 'u-ananya', 'This trek is not listed'),
        ('brahmatal', null, 'Sign in to book'),
      ]) {
        await pumpScreen(tester, const SizedBox());
        await pumpScreen(tester, BookingFlowScreen(trekId: trekId), as: who);
        expect(find.text(title), findsOneWidget, reason: '$who, $trekId');
        expect(find.byType(SlideToConfirm), findsNothing);
      }
    });

    testWidgets('stops when an admin pauses booking half-way', (tester) async {
      final container = await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: 'ba-brahmatal-20270225'),
      );
      await _tap(tester, 'Choose people');
      container.read(sessionProvider.notifier).signInAs('u-kabir');
      container
          .read(flagsProvider.notifier)
          .set(container.read(flagsProvider).copyWith(bookingOpen: false));
      container.read(sessionProvider.notifier).signInAs('u-ananya');
      await letSettle(tester);
      expect(find.text('Booking is paused for now'), findsOneWidget);
    });

    testWidgets('the amount stays readable on a small phone with large letters', (tester) async {
      await pumpScreen(
        tester,
        const BookingFlowScreen(trekId: 'brahmatal', batchId: 'ba-brahmatal-20270225'),
        size: _small,
        textScale: 1.6,
      );
      await _tap(tester, 'Choose people');
      await _tap(tester, 'Choose extras');
      await _tap(tester, 'Look it over');
      final slide = find.byType(SlideToConfirm);
      expect(find.textContaining('₹8,925 in all.'), findsOneWidget);
      final words = find.descendant(of: slide, matching: find.text('Slide to pay'));
      expect(tester.getTopLeft(words).dx, greaterThan(tester.getTopLeft(slide).dx + 64));
    });

    test('someone under 18 needs an adult on the same booking', () {
      const child = Participant(name: 'Ira', age: 14), other = Participant(name: 'Om', age: 17);
      const adult = Participant(name: 'Asha', age: 41);
      expect(gapIn([child, other], seatsLeft: 5), PeopleGap.adult);
      expect(gapIn([child, adult], seatsLeft: 5), isNull);
      expect(gapIn([child, adult], seatsLeft: 1), PeopleGap.seats);
      expect(gapIn([], seatsLeft: 5), PeopleGap.nobody);
      expect(
        gapIn([const Participant(name: 'Me', age: 0, isSelf: true)], seatsLeft: 5),
        PeopleGap.myAge,
      );
    });

    testWidgets('the blood group comes from the profile unless they say otherwise', (tester) async {
      final container = await pumpScreen(tester, const SizedBox());
      const trek = 'kedarkantha';
      String? blood() => container.read(draftPeopleProvider(trek)).single.bloodGroup;
      expect(blood(), 'B+');
      container.read(bookingDraftProvider(trek).notifier).setMe(age: 30);
      expect(blood(), isNull);
      container.read(bookingDraftProvider(trek).notifier).setMe(age: 30, bloodGroup: 'O+');
      expect(blood(), 'O+');
      container.read(bookingDraftProvider(trek).notifier).clear();
      // Taken back in the profile, it does not return from an earlier booking.
      container.read(usersProvider.notifier).updateMe((me) => me.copyWith(bloodGroup: () => null));
      expect(blood(), isNull);
    });

    testWidgets('the bill adds up to what the store charges', (tester) async {
      final container = await pumpScreen(tester, const SizedBox());
      final batch = container.read(batchByIdProvider(_batch))!;
      for (final heads in [1, 2, 4, 6, 7]) {
        for (final extras in const [
          Extras(),
          Extras(offloading: true, transport: true, gearIds: {'rucksack', 'down-jacket'}),
        ]) {
          final lines = fareLines(batch, heads: heads, extras: extras);
          expect(
            lines.fold(0, (sum, line) => sum + line.amountInr),
            fareFor(batch, heads: heads, extras: extras).total,
          );
        }
      }
    });
  });

  group('cancelling', () {
    test('the refund steps are the policy, as dates', () {
      final steps = refundSteps(
        start: DateTime(2027, 3, 20),
        today: DateTime(2027, 3, 1),
        totalInr: 10000,
      );
      expect([for (final step in steps) step.percent], [70, 40, 0]);
      expect(steps.first.until, DateTime(2027, 3, 5));
      expect(steps.first.amountInr, 7000);
      expect(steps.last.until, isNull);
    });

    testWidgets('shows what comes back, and that is what comes back', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _later));
      final trip = container.read(tripByIdProvider(_later))!;
      final refund = RefundPolicy.refundFor(
        trip.booking.fare.total,
        trip.batch.start,
        container.read(todayProvider),
      );
      expect(refund, greaterThan(0));
      await tester.scrollUntilVisible(
        find.text('Cancel this trip'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, 'Cancel this trip');
      expect(find.bySemanticsLabel(RegExp('₹3,641')), findsWidgets);
      expect(refund, 3641);
      await _slide(tester);
      await letSettle(tester, 3);

      final after = container.read(bookingByIdProvider(_later))!;
      expect(after.status, BookingStatus.cancelled);
      expect(after.refundInr, refund);
      expect(find.text('Cancel this trip'), findsNothing);
    });

    testWidgets('can be thought better of', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _later));
      await tester.scrollUntilVisible(
        find.text('Cancel this trip'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, 'Cancel this trip');
      await _tap(tester, 'Keep the trip');
      expect(container.read(bookingByIdProvider(_later))!.status, BookingStatus.confirmed);
    });
  });

  group('pass', () {
    testWidgets('brings the code into view from the foot of the page', (tester) async {
      await pumpScreen(tester, const PassScreen(bookingId: _trip));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await letSettle(tester, 1);
      expect(find.byType(PassQr).hitTestable(), findsNothing);
      await tester.tap(find.text('Show the code'));
      await letSettle(tester, 2);
      final code = tester.getRect(find.byType(PassQr));
      expect(code.top, greaterThan(0));
      expect(code.bottom, lessThan(tester.getRect(find.text('Turn back')).top));
    });

    testWidgets('its code leads back to the booking', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      await _tap(tester, 'Show the code');
      final booking = container.read(bookingByIdProvider(_trip))!;
      final pass = BoardingPass.tryParse(tester.widget<PassQr>(find.byType(PassQr)).text)!;
      expect(pass.code, booking.code);
      expect(pass.batchId, booking.batchId);
      expect(pass.heads, 2);
    });

    testWidgets('is stamped while they watch when the leader checks them in', (tester) async {
      final container = await pumpScreen(tester, const PassScreen(bookingId: _trip));
      expect(find.byType(TicketStamp), findsNothing);
      _checkIn(container);
      await letSettle(tester, 4);
      expect(find.byType(TicketStamp), findsOneWidget);
      expect(find.bySemanticsLabel('Checked in, by Stanzin'), findsOneWidget);
    });

    testWidgets('of somebody else stays shut', (tester) async {
      await pumpScreen(tester, const PassScreen(bookingId: _trip), as: 'u-rahul');
      expect(find.text('This pass is not yours'), findsOneWidget);
      expect(find.textContaining('TRK-'), findsNothing);
    });

    testWidgets('offers to tell home and to remind', (tester) async {
      await pumpScreen(tester, const PassScreen(bookingId: _trip));
      await tester.scrollUntilVisible(
        find.text('Remind me of trips'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Tell someone at home'), findsOneWidget);
    });
  });

  group('trips', () {
    testWidgets('the next one leads to its pass, room and bills', (tester) async {
      for (final (label, route) in [
        ('Open pass', Routes.pass(_trip)),
        ('Packing', Routes.packing('brahmatal')),
        ('Shared bills', Routes.split(_trip)),
        ('Batch room', Routes.room(_batch)),
      ]) {
        await pumpScreen(tester, const SizedBox());
        await pumpScreen(tester, const TripsScreen());
        await _tap(tester, label);
        expect(pushed.last, route);
      }
    });

    testWidgets('is ready once everything that matters is in', (tester) async {
      final read = await pumpScreen(tester, const TripsScreen());
      final trek = read.read(trekByIdProvider('brahmatal'))!;
      expect(find.text('Still to do'), findsOneWidget);
      for (final permit in read.read(papersProvider(trek.id))) {
        if (!read.read(permitsDoneProvider(trek.id)).contains(permit)) {
          read.read(permitsDoneProvider(trek.id).notifier).toggle(permit);
        }
      }
      final packing = read.read(packingProvider(trek.id).notifier);
      for (final id in mustBring(read.read(packingListProvider(trek.id)))) {
        if (!read.read(packingProvider(trek.id)).packed.contains(id)) packing.toggle(id);
      }
      await letSettle(tester);
      final (:done, :all) = read.read(essentialsProvider(trek.id));
      expect(done, all);
      expect(find.textContaining('The essentials are in, '), findsOneWidget);
    });

    testWidgets('a cancelled next trip makes way for the one after', (tester) async {
      final container = await pumpScreen(tester, const TripsScreen());
      expect(find.text('Brahmatal'), findsOneWidget);
      container.read(bookingsProvider.notifier).cancel(_trip);
      await letSettle(tester, 3);
      expect(container.read(nextTripProvider)!.booking.id, _later);
      expect(find.text('Meesapulimala'), findsOneWidget);
    });
  });

  group('shared bills', () {
    final people = ['Asha Rao', 'Bela Sen', 'Chetan Joshi'];
    Expense bill(
      int amount,
      String by,
      List<String> among, {
      String title = 'Jeep',
      bool back = false,
    }) => Expense(
      id: '$title-$amount',
      groupId: _trip,
      title: title,
      amountInr: amount,
      paidBy: by,
      among: among,
      at: testNow,
      isPayback: back,
    );

    test('paying what it says makes everyone even, to the rupee', () {
      for (final amount in [1, 100, 1000, 2501, 99999]) {
        var bills = [
          bill(amount, people[0], people),
          bill(amount ~/ 2 + 1, people[1], people.sublist(1)),
          bill(777, people[2], people, title: 'Food'),
        ];
        expect(balances(bills, people).values.fold(0, (a, b) => a + b), 0);
        // One at a time, the way they are ticked off.
        for (var i = 0; i < people.length; i++) {
          final open = settle(bills, people);
          if (open.isEmpty) break;
          final next = open.first;
          bills = [
            bill(next.amountInr, next.from, [next.to], back: true),
            ...bills,
          ];
        }
        expect(settle(bills, people), isEmpty, reason: '$amount');
        expect(balances(bills, people).values, everyElement(0));
      }
    });

    test('money handed back is not spending', () {
      final bills = [
        bill(900, people[0], people),
        bill(300, people[1], [people[0]], back: true),
      ];
      expect(totalOf(bills), 900);
    });

    test('people who share a first name keep their whole name', () {
      final names = Nicknames(const [
        Participant(id: 'p1', name: 'Amit Rao', age: 30, isSelf: true),
        Participant(id: 'p2', name: 'Amit Shah', age: 30),
        Participant(id: 'p3', name: 'Neha Jain', age: 30),
        Participant(id: 'p4', name: 'Amit Shah', age: 9),
      ]);
      expect(names.start('p1'), 'You');
      expect(names.of('p2'), 'Amit Shah');
      expect(names.inside('p3'), 'Neha');
      expect(names.of('p4'), 'Amit Shah 2');
    });

    testWidgets('mark as paid settles it', (tester) async {
      final container = await pumpScreen(tester, const SplitScreen(bookingId: _trip));
      expect(find.text('Tejas pays you'), findsOneWidget);
      await _tap(tester, 'Mark as paid');
      expect(find.text('Everyone is even. Nobody owes anybody.'), findsOneWidget);
      final bills = container.read(expensesForProvider(_trip));
      expect(bills.first.isPayback, isTrue);
      expect(
        settle(bills, [
          for (final person in container.read(bookingByIdProvider(_trip))!.people) person.id,
        ]),
        isEmpty,
      );
      expect(
        splitMessage(container.read(tripByIdProvider(_trip))!, bills),
        allOf(
          contains('Everyone is even.'),
          contains('Tejas has paid Ananya ₹1,560'),
          contains('not a real departure'),
        ),
      );
    });

    testWidgets('a bill is added for the right people, and can go again', (tester) async {
      final container = await pumpScreen(tester, const SplitScreen(bookingId: _trip));
      await _tap(tester, 'Add a bill');
      await _tap(tester, 'Add the bill');
      expect(find.text('Write what it cost.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '901');
      await _tap(tester, 'Food');
      await _tap(tester, 'Add ₹901');
      final added = container.read(expensesForProvider(_trip)).first;
      final people = container.read(bookingByIdProvider(_trip))!.people;
      expect((added.title, added.amountInr, added.paidBy), ('Food', 901, people.first.id));
      expect(added.among, [for (final person in people) person.id]);

      await tester.scrollUntilVisible(
        find.text('Food'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, 'Food');
      expect(find.text('₹450.50'), findsNWidgets(2));
      await _tap(tester, 'Delete this bill');
      expect(
        container.read(expensesForProvider(_trip)).map((e) => e.id),
        isNot(contains(added.id)),
      );
    });

    testWidgets('are only for the person who booked', (tester) async {
      await pumpScreen(tester, const SplitScreen(bookingId: _trip), as: 'u-rahul');
      expect(find.text('These bills are not yours'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
    });
  });

  group('batch room', () {
    testWidgets('a ready line is filled in first, then sent', (tester) async {
      final container = await pumpScreen(tester, const BatchRoomScreen(batchId: _batch));
      final before = container.read(roomProvider(_batch)).length;
      await _tap(tester, 'Anyone for a shared cab?');
      expect(container.read(roomProvider(_batch)), hasLength(before));
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await letSettle(tester);
      final messages = container.read(roomProvider(_batch));
      expect(messages, hasLength(before + 1));
      expect(messages.last.text, 'Anyone for a shared cab?');
      expect(messages.last.authorId, 'u-ananya');
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    });

    testWidgets('sending keeps the keyboard', (tester) async {
      await pumpScreen(tester, const BatchRoomScreen(batchId: _batch));
      await tester.enterText(find.byType(TextField), 'Packed');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await letSettle(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('Packed'), findsOneWidget);
    });

    testWidgets('its leader pins a message, and the trekkers hear of it', (tester) async {
      final container = await pumpScreen(
        tester,
        const BatchRoomScreen(batchId: _batch),
        as: 'u-stanzin',
      );
      await tester.tap(find.textContaining('That makes five'));
      await letSettle(tester);
      await _tap(tester, 'Pin it for everyone');
      expect(find.textContaining('That makes five'), findsNWidgets(2));
      expect(find.text('and 1 more note'), findsOneWidget);
      container.read(sessionProvider.notifier).signInAs('u-ananya');
      expect(container.read(myNoticesProvider).first.route, Routes.room(_batch));
    });

    testWidgets('trekkers cannot pin', (tester) async {
      await pumpScreen(tester, const BatchRoomScreen(batchId: _batch));
      await tester.longPress(find.textContaining('That makes five'));
      await letSettle(tester);
      expect(find.text('Copy the text'), findsOneWidget);
      expect(find.text('Pin it for everyone'), findsNothing);
    });

    testWidgets('outsiders stay outside and learn how to get in', (tester) async {
      for (final (who, title) in const [
        ('u-ishaan', 'This room is for the batch'),
        ('u-bikram', 'This is not your batch'),
        (null, 'Sign in to see the room'),
      ]) {
        await pumpScreen(tester, const SizedBox());
        await pumpScreen(tester, const BatchRoomScreen(batchId: _batch), as: who);
        expect(find.text(title), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.textContaining('That makes five'), findsNothing);
      }
    });

    testWidgets('cancelling closes the door', (tester) async {
      final container = await pumpScreen(tester, const BatchRoomScreen(batchId: _batch));
      container.read(bookingsProvider.notifier).cancel(_trip);
      await letSettle(tester);
      expect(find.text('You gave up your seat'), findsOneWidget);
    });

    testWidgets('an admin reads but does not write', (tester) async {
      await pumpScreen(tester, const BatchRoomScreen(batchId: _batch), as: 'u-kabir');
      expect(find.textContaining('That makes five'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('the ready lines follow the trip', (tester) async {
      final container = await pumpScreen(tester, const SizedBox());
      final batch = container.read(batchByIdProvider(_batch))!;
      List<String> on(int day, int hour) =>
          quickReplies(batch, DateTime(2027, 1, day, hour), runsIt: false);
      expect(on(9, 8), isNot(contains('Running late')));
      expect(on(14, 8), contains('On my way'));
      // The jeeps leave at six.
      expect(on(15, 7), contains('Reached the meeting point'));
      expect(on(17, 10), contains('Reached camp'));
      expect(on(25, 10), contains('Thank you, everyone'));
    });

    test('messages are grouped by day and by person', () {
      RoomMessage at(String id, String by, DateTime when) =>
          RoomMessage(id: id, batchId: _batch, authorId: by, text: id, at: when);
      final lines = RoomLine.of([
        at('a', 'u-1', DateTime(2027, 1, 8, 9)),
        at('b', 'u-1', DateTime(2027, 1, 8, 9, 5)),
        at('c', 'u-2', DateTime(2027, 1, 8, 9, 6)),
        at('d', 'u-2', DateTime(2027, 1, 9, 9, 6)),
      ]);
      expect([for (final line in lines) line.opensDay], [true, false, false, true]);
      expect([for (final line in lines) line.opens], [true, false, true, true]);
      expect([for (final line in lines) line.closes], [false, true, true, true]);
    });
  });

  group('every screen stands for', () {
    final screens = <String, Widget>{
      'flow': const BookingFlowScreen(trekId: 'brahmatal'),
      'closed trek': const BookingFlowScreen(trekId: 'kashmir-great-lakes'),
      'trips': const TripsScreen(),
      'pass': const PassScreen(bookingId: _trip),
      'used pass': const PassScreen(bookingId: 'bk-10'),
      'cancelled pass': const PassScreen(bookingId: 'bk-13'),
      'split': const SplitScreen(bookingId: _trip),
      'split alone': const SplitScreen(bookingId: _later),
      'room': const BatchRoomScreen(batchId: _batch),
      'no pass': const PassScreen(bookingId: 'gone'),
      'no split': const SplitScreen(bookingId: 'gone'),
      'no room': const BatchRoomScreen(batchId: 'gone'),
    };
    for (final who in ['u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir', 'u-pankaj']) {
      testWidgets(who, (tester) async {
        for (final MapEntry(:key, :value) in screens.entries) {
          for (final cramped in [false, true]) {
            await pumpScreen(tester, const SizedBox());
            await pumpScreen(
              tester,
              value,
              as: who,
              dark: !cramped,
              still: cramped,
              size: cramped ? _small : const Size(390, 844),
              textScale: cramped ? 1.6 : 1,
            );
            for (var i = 0; i < 4; i++) {
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, -450),
                warnIfMissed: false,
              );
              await tester.pump(const Duration(milliseconds: 300));
            }
            expect(tester.takeException(), isNull, reason: '$key, cramped: $cramped');
          }
        }
      });
    }
  });
}
