import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/reminders/reminders.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';

import '../domain/sample.dart';
import '../support/reminders.dart';
import 'phone.dart';

void main() {
  late PaperBoard board;
  late Phone phone;

  setUp(() {
    board = PaperBoard();
    phone = Phone(overrides: [reminderBoardProvider.overrideWithValue(board)]);
  });

  Future<bool> turn(bool on) => phone.read(reminderSwitchProvider)(on);

  test('nothing is said until someone asks for it', () async {
    final batch = phone.openBatch(inDays: 20);
    phone
      ..join('Asha')
      ..book(batch);
    expect(phone.read(remindersProvider), isEmpty);
    expect(await turn(true), isTrue);
    expect(phone.read(remindersProvider), hasLength(2));
    expect(await turn(false), isTrue);
    expect(phone.read(remindersProvider), isEmpty);
  });

  test('a phone that says no leaves them off', () async {
    board.allowed = false;
    expect(await turn(true), isFalse);
    expect(phone.read(settingsProvider).reminders, isFalse);
  });

  test('a trip is announced a week before and on the evening before', () async {
    final batch = phone.openBatch(inDays: 20);
    phone.join('Asha');
    final booking = phone.book(batch);
    await turn(true);

    final trek = phone.read(trekByIdProvider(batch.trekId))!;
    final [week, evening] = phone.read(remindersProvider);
    expect(week.at, batch.start.plusDays(-7).add(const Duration(hours: 18, minutes: 30)));
    expect(week.route, Routes.packing(batch.trekId));
    expect(evening.at, batch.start.plusDays(-1).add(const Duration(hours: 18, minutes: 30)));
    expect(evening.title, '${trek.name} starts tomorrow');
    expect(evening.body, contains(batch.meetingPoint));
    expect(evening.body, contains('6:30 am'));
    expect(evening.route, Routes.pass(booking.id));
  });

  test('whoever booked only for friends is not told to pack', () async {
    final batch = phone.openBatch(inDays: 20);
    phone.join('Asha');
    phone
        .read(bookingsProvider.notifier)
        .book(
          batchId: batch.id,
          people: const [Participant(name: 'Norbu Dolma', age: 30)],
        );
    await turn(true);
    final [evening] = phone.read(remindersProvider);
    expect(evening.body, startsWith('The people you booked for have to be at'));
  });

  test('what is past is not said again, and a cancelled trip says nothing', () async {
    final batch = phone.openBatch(inDays: 3);
    phone.join('Asha');
    final booking = phone.book(batch);
    await turn(true);
    expect(phone.read(remindersProvider).single.route, Routes.pass(booking.id));

    phone.read(bookingsProvider.notifier).cancel(booking.id);
    expect(phone.read(remindersProvider), isEmpty);
  });

  test('a leader hears of the batch they take out, with the number of people', () async {
    final leader = phone.join('Dorje', role: Role.leader);
    final batch = phone.openBatch(inDays: 12, offlineSeats: 2, leaderId: leader.id);
    phone
      ..join('Asha')
      ..book(batch, friends: 1)
      ..as(leader.id);
    await turn(true);

    final reminder = phone.read(remindersProvider).single;
    expect(reminder.at, batch.start.plusDays(-1).add(const Duration(hours: 18, minutes: 30)));
    expect(reminder.title, startsWith('You lead '));
    expect(reminder.body, contains('4 people, Gate at 6:30 am'));
    expect(reminder.route, Routes.roster);
  });

  test('an organiser who does not lead it themselves is not told that they do', () async {
    final leader = phone.join('Dorje', role: Role.leader);
    phone
      ..openBatch(inDays: 12, leaderId: leader.id)
      ..as(DemoAccounts.organiser);
    expect(phone.read(myBatchesProvider), isNotEmpty);
    await turn(true);
    expect(phone.read(remindersProvider), isEmpty);
  });

  test('a trek that may not be walked says so before anything else', () async {
    final trek = phone.listTrek(ridge.copyWith(avoidMonths: const [], access: Access.restricted));
    final batch = phone.openBatch(trek: trek, inDays: 20);
    phone
      ..join('Asha')
      ..book(batch);
    await turn(true);
    expect(phone.read(remindersProvider), hasLength(2));
    for (final reminder in phone.read(remindersProvider)) {
      expect(reminder.body, contains('restricted'));
      expect(reminder.body, isNot(contains('rucksack')));
    }
  });
}
