import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/health.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';

import '../domain/sample.dart';
import 'phone.dart';

void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  test('everyone has their own saved treks, packing and training', () {
    const people = [null, DemoAccounts.explorer, DemoAccounts.member];
    for (final id in people) {
      phone.as(id);
      final who = id ?? 'guest';
      phone.read(savedTreksProvider.notifier).toggle(who);
      phone.read(packingProvider('ridge').notifier)
        ..toggle(who)
        ..addCustom(' Mug of $who ');
      phone.read(trainingProvider.notifier).toggle(who);
    }
    for (final id in people) {
      phone.as(id);
      final who = id ?? 'guest';
      expect(phone.read(savedTreksProvider), contains(who));
      expect(phone.read(trainingProvider), contains(who));
      final packing = phone.read(packingProvider('ridge'));
      expect(packing.packed, {who});
      expect(packing.custom.single.name, 'Mug of $who');
    }
    expect(phone.read(savedTreksProvider), isNot(contains('guest')));
  });

  test('several treks are kept at once, without losing one that is there', () {
    phone.as(null);
    final saved = phone.read(savedTreksProvider.notifier)..toggle('a');
    saved.addAll(['a', 'b', 'c']);
    expect(phone.read(savedTreksProvider), {'a', 'b', 'c'});
  });

  test('unpacking everything keeps what people added themselves', () {
    Packing now() => phone.read(packingProvider('ridge'));
    final packing = phone.read(packingProvider('ridge').notifier)
      ..addCustom('Mug')
      ..addCustom('  ')
      ..toggle('boots');
    final mug = now().custom.single;
    packing.toggle(mug.id);
    expect(now().packed, {'boots', mug.id});
    packing.reset();
    expect(now().packed, isEmpty);
    expect(now().custom, [mug]);
    packing
      ..toggle(mug.id)
      ..removeCustom(mug.id);
    expect(now().custom, isEmpty);
    expect(now().packed, isEmpty);
  });

  test('the packing list follows the month of the trip', () {
    final trek = phone.listTrek(
      ridge.copyWith(
        avoidMonths: const [],
        high: const GeoSpot(name: 'Top', altitudeM: 3810, lat: 31, lng: 78),
      ),
    );
    Set<GearWhen> reasons() => {
      for (final item in phone.read(packingListProvider(trek.id))) ...item.when,
    };
    phone.as(null);
    expect(reasons(), contains(GearWhen.always));
    expect(phone.read(packingListProvider('none')), isEmpty);

    final inMay = phone.read(packingListProvider(trek.id)).map((item) => item.id).toList();
    final inAugust = phone.openBatch(trek: trek, inDays: 85);
    expect(inAugust.start.month, 8);
    phone.as(DemoAccounts.member);
    phone.book(inAugust);
    final then = phone.read(packingListProvider(trek.id)).map((item) => item.id).toList();
    expect(then, isNot(inMay));
  });

  test('a lesson pays once, and again only for doing better', () {
    final lesson = lessons.firstWhere((lesson) => lesson.quiz.length >= 2);
    final learn = phone.read(learnProvider.notifier);
    phone.as(DemoAccounts.explorer);
    final xp = phone.read(currentUserProvider)!.xp;
    expect(learn.complete(lesson.id, 1), Xp.lesson + Xp.rightAnswer);
    expect(learn.complete(lesson.id, 1), 0);
    expect(learn.complete(lesson.id, 0), 0);
    expect(phone.read(learnProvider)[lesson.id], 1);
    expect(learn.complete(lesson.id, 99), (lesson.quiz.length - 1) * Xp.rightAnswer);
    expect(
      phone.read(currentUserProvider)!.xp,
      xp + Xp.lesson + lesson.quiz.length * Xp.rightAnswer,
    );
    expect(learn.complete('no-such-lesson', 3), 0);

    phone.as(null);
    expect(learn.complete(lesson.id, 2), 0);
    expect(phone.read(learnProvider)[lesson.id], 2);
  });

  test('comparing keeps the last two picked', () {
    final settings = phone.read(settingsProvider.notifier);
    ['a', 'b', 'c'].forEach(settings.toggleCompare);
    expect(phone.read(settingsProvider).compareIds, ['b', 'c']);
    settings.toggleCompare('b');
    expect(phone.read(settingsProvider).compareIds, ['c']);
  });

  test('the journal takes a trek from memory, without XP', () {
    final trek = phone.listTrek();
    final zara = phone.join('Zara Ansari');
    final journal = phone.read(journalProvider.notifier);
    final log = journal.add(trekId: trek.id, startedAt: DateTime(2024, 5, 3), notes: ' Windy ');
    expect(log.distanceKm, trek.distanceKm);
    expect(log.maxAltitudeM, trek.high.altitudeM);
    expect(log.notes, 'Windy');
    expect(phone.read(passportProvider).stamps.single.trekId, trek.id);
    expect(phone.user(zara.id).xp, zara.xp);

    journal.update(log.id, (log) => log.copyWith(notes: 'Very windy', finished: false));
    expect(phone.read(myLogsProvider).single.notes, 'Very windy');
    expect(phone.read(passportProvider).stamps, isEmpty);
    expect(
      () => journal.add(trekId: trek.id, startedAt: phone.now.plusDays(1)),
      refuses(Refusal.invalid),
    );
    expect(() => journal.add(trekId: 'none', startedAt: phone.now), refuses(Refusal.notFound));

    phone.as(DemoAccounts.member);
    expect(() => journal.remove(log.id), refuses(Refusal.notFound));
    expect(() => journal.update(log.id, (log) => log), refuses(Refusal.notFound));
    expect(() => journal.restore(log), refuses(Refusal.notYours));
    phone.as(zara.id);
    journal.remove(log.id);
    expect(phone.read(myLogsProvider), isEmpty);
  });

  test('shared bills belong to the person who booked', () {
    final batch = phone.openBatch();
    phone.as(DemoAccounts.member);
    final booking = phone.book(batch, friends: 1);
    final people = [for (final person in booking.people) person.id];
    final expenses = phone.read(expensesProvider.notifier);
    Expense add({String title = 'Tea', int amountInr = 90, List<String>? among}) => expenses.add(
      groupId: booking.id,
      title: title,
      amountInr: amountInr,
      paidBy: people.first,
      among: among ?? people,
    );
    final tea = add(title: ' Tea ');
    expect(tea.title, 'Tea');
    expect(settle(phone.read(expensesForProvider(booking.id)), people), [
      (from: people.last, to: people.first, amountInr: 45),
    ]);
    for (final wrong in [
      () => add(title: ' '),
      () => add(amountInr: 0),
      () => add(among: const []),
      () => add(among: const ['p-somebody-else']),
    ]) {
      expect(wrong, refuses(Refusal.invalid));
    }

    phone.join('Zara Ansari');
    expect(add, refuses(Refusal.notYours));
    expect(() => expenses.remove(tea.id), refuses(Refusal.notYours));
    phone.as(DemoAccounts.member);
    expenses.remove(tea.id);
    expect(phone.read(expensesForProvider(booking.id)), isEmpty);
  });

  test('two people with one name stay two, and a payment back is marked as one', () {
    final batch = phone.openBatch();
    phone.as(DemoAccounts.member);
    final booking = phone
        .read(bookingsProvider.notifier)
        .book(
          batchId: batch.id,
          people: const [
            Participant(name: 'Ananya Deshmukh', age: 30, isSelf: true),
            Participant(name: 'Amit Rao', age: 40),
            Participant(name: 'Amit Rao', age: 12),
          ],
        );
    final people = [for (final person in booking.people) person.id];
    final expenses = phone.read(expensesProvider.notifier);
    List<Settlement> open() => settle(phone.read(expensesForProvider(booking.id)), people);
    // Somebody may well call a bill that.
    final bill = expenses.add(
      groupId: booking.id,
      title: Expense.paidBack,
      amountInr: 300,
      paidBy: people.first,
      among: [people.last],
    );
    expect(bill.isPayback, isFalse);
    expect(open(), [(from: people.last, to: people.first, amountInr: 300)]);

    expect(expenses.payBack(booking.id, open().single).isPayback, isTrue);
    expect(open(), isEmpty);
    phone.join('Zara Ansari');
    expect(
      () => expenses.payBack(booking.id, (from: people.last, to: people.first, amountInr: 1)),
      refuses(Refusal.notYours),
    );
  });

  test('health checks are written by the batch leader and shown to those running it', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    phone.as(DemoAccounts.member);
    final person = phone.book(batch).people.single;
    HealthReading log({String? participantId, int spo2 = 91, int pulse = 84}) => phone
        .read(healthProvider.notifier)
        .add(
          batchId: batch.id,
          participantId: participantId ?? person.id,
          spo2: spo2,
          pulse: pulse,
          altitudeM: 3100,
        );

    phone.join('Other Leader', role: Role.leader);
    expect(log, refuses(Refusal.notYours));

    phone.as(leader.id);
    log();
    phone.now = phone.now.add(const Duration(hours: 10));
    final latest = log(spo2: 78);
    expect(latest.participantName, 'Ananya Deshmukh');
    expect(phone.read(rosterProvider(batch.id)).single.latest!.id, latest.id);
    expect(phone.read(batchHealthProvider(batch.id)).map((r) => r.spo2), [78, 91]);
    expect(() => log(participantId: 'stranger'), refuses(Refusal.notFound));
    for (final wrong in [() => log(spo2: 9), () => log(spo2: 101), () => log(pulse: 8)]) {
      expect(wrong, refuses(Refusal.invalid));
    }

    phone.as(DemoAccounts.admin);
    expect(phone.read(batchHealthProvider(batch.id)), hasLength(2));
    phone.as(DemoAccounts.member);
    expect(phone.read(batchHealthProvider(batch.id)), isEmpty);
  });

  test('a headcount names who is missing among those who came', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    phone.as(DemoAccounts.member);
    final booking = phone.book(batch, friends: 2);
    final [me, one, late] = booking.people;

    phone.as(leader.id);
    final counts = phone.read(headcountsProvider.notifier);
    Headcount count(Set<String> here) => counts.record(batchId: batch.id, here: here);
    expect(() => count({me.id}), refuses(Refusal.invalid));

    final desk = phone.read(bookingsProvider.notifier)
      ..checkIn(booking.id, me.id)
      ..checkIn(booking.id, one.id);
    final first = count({me.id});
    expect((first.total, first.here), (2, 1));
    expect(first.missing, [one.name]);
    desk.checkIn(booking.id, late.id);
    expect(count({me.id, one.id, late.id}).everyoneHere, isTrue);
    expect(phone.read(batchHeadcountsProvider(batch.id)).map((c) => c.total), [3, 2]);

    phone.join('Other Leader', role: Role.leader);
    expect(() => count({me.id}), refuses(Refusal.notYours));
    expect(phone.read(batchHeadcountsProvider(batch.id)), isEmpty);
    phone.as(DemoAccounts.admin);
    expect(phone.read(batchHeadcountsProvider(batch.id)), hasLength(2));
  });

  test('permits that are sorted out are remembered for each person', () {
    final permits = permitsDoneProvider('goechala');
    phone.as(DemoAccounts.member);
    phone.read(permits.notifier).toggle('Park entry');
    expect(phone.read(permits), {'Park entry'});
    phone.as(DemoAccounts.explorer);
    expect(phone.read(permits), isEmpty);
    phone.as(DemoAccounts.member);
    phone.read(permits.notifier).toggle('Park entry');
    expect(phone.read(permits), isEmpty);
  });

  group('Ticks belong to a trip', () {
    late Trek trek;
    Packing packing() => phone.read(packingProvider(trek.id));
    Set<String> permits() => phone.read(permitsDoneProvider(trek.id));
    void tickAll() {
      phone.read(packingProvider(trek.id).notifier).toggle('boots');
      phone.read(permitsDoneProvider(trek.id).notifier).toggle('Forest permit');
    }

    /// Meera's batch [inDays] from now, booked by Asha.
    Booking bookAgain(String who, int inDays) {
      final batch = phone.openBatch(trek: trek, inDays: inDays);
      phone.as(who);
      return phone.book(batch);
    }

    setUp(() => trek = phone.listTrek(ridge.copyWith(avoidMonths: const [])));

    test('the second trip to a trek starts with nothing ticked', () {
      final who = phone.join('Asha').id;
      bookAgain(who, 20);
      tickAll();
      phone.read(packingProvider(trek.id).notifier).addCustom('Harmonica');
      phone
        ..now = phone.now.plusDays(30)
        ..wake();
      expect(packing().packed, isEmpty);
      expect(permits(), isEmpty);

      bookAgain(who, 25);
      expect(packing().packed, isEmpty);
      expect(permits(), isEmpty);
      // What they added themselves is theirs, whatever the trip.
      expect(packing().custom.single.name, 'Harmonica');
    });

    test('cancelling and booking another date starts afresh too', () {
      final who = phone.join('Asha').id;
      final first = bookAgain(who, 20);
      tickAll();
      phone.read(bookingsProvider.notifier).cancel(first.id);
      expect(permits(), isEmpty);
      bookAgain(who, 40);
      expect(packing().packed, isEmpty);
      expect(permits(), isEmpty);
    });

    test('what was ticked before there was a date goes along, once', () {
      final who = phone.join('Asha').id;
      tickAll();
      bookAgain(who, 20);
      expect(packing().packed, {'boots'});
      expect(permits(), {'Forest permit'});
      phone
        ..now = phone.now.plusDays(30)
        ..wake();
      bookAgain(who, 25);
      expect(packing().packed, isEmpty);
      expect(permits(), isEmpty);
    });

    test('two trips ahead keep their ticks apart', () {
      final who = phone.join('Asha').id;
      bookAgain(who, 60);
      tickAll();
      // An earlier date comes first from now on.
      final sooner = bookAgain(who, 20);
      expect(packing().packed, isEmpty);
      phone.read(bookingsProvider.notifier).cancel(sooner.id);
      expect(packing().packed, {'boots'});
      expect(permits(), {'Forest permit'});
    });

    test('a list from before ticks knew their trip goes to the first one', () async {
      final who = phone.join('Asha').id;
      bookAgain(who, 20);
      await phone.restart();
      phone.storage.raw['packing.${trek.id}.$who'] =
          '{"packed":["boots"],"custom":[{"id":"my-1","name":"Mug"}]}';
      phone.storage.raw['permits.${trek.id}.$who'] = '["Forest permit"]';
      await phone.restart();
      phone.as(who);
      expect(packing().packed, {'boots'});
      expect(permits(), {'Forest permit'});

      phone
        ..now = phone.now.plusDays(30)
        ..wake();
      bookAgain(who, 25);
      expect(packing().packed, isEmpty);
      expect(packing().custom.single.name, 'Mug');
      expect(permits(), isEmpty);
    });

    test('a permit is for a date, so it goes when the date moves', () {
      final who = phone.join('Asha').id;
      final booking = bookAgain(who, 20);
      tickAll();
      phone.as(DemoAccounts.organiser);
      phone
          .read(batchesProvider.notifier)
          .update(booking.batchId, start: phone.now.plusDays(27), note: 'Snow');
      phone.as(who);
      expect(permits(), isEmpty);
      expect(packing().packed, {'boots'});
    });
  });
}
