import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/settings.dart';

import 'phone.dart';

/// Which notices say that something will not happen.
void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  Notice newestOf(String userId) {
    phone.as(userId);
    return phone.read(myNoticesProvider).first;
  }

  test('a cancelled booking is a setback for everybody who counted on it, for good', () async {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    phone.as(DemoAccounts.member);
    final booking = phone.book(batch);
    final all = [DemoAccounts.member, DemoAccounts.organiser, leader.id];
    expect(all.map((id) => newestOf(id).isSetback), everyElement(isFalse));

    phone.as(DemoAccounts.member);
    phone.read(bookingsProvider.notifier).cancel(booking.id);
    expect(all.map((id) => newestOf(id).isSetback), everyElement(isTrue));

    await phone.restart();
    expect(all.map((id) => newestOf(id).isSetback), everyElement(isTrue));
  });

  test('so is a batch that does not run, for those who booked and who leads', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(leaderId: leader.id);
    phone.as(DemoAccounts.member);
    phone.book(batch);
    phone.as(DemoAccounts.organiser);
    phone.read(batchesProvider.notifier).cancel(batch.id);
    expect(newestOf(DemoAccounts.member).isSetback, isTrue);
    expect(newestOf(leader.id).isSetback, isTrue);
  });

  test('booking that is closed is one, and booking that is open again is not', () {
    phone.as(DemoAccounts.admin);
    phone.read(flagsProvider.notifier).set(const AppFlags(bookingOpen: false));
    expect(newestOf(DemoAccounts.organiser).isSetback, isTrue);
    phone.as(DemoAccounts.admin);
    phone.read(flagsProvider.notifier).set(const AppFlags());
    expect(newestOf(DemoAccounts.organiser).isSetback, isFalse);
  });
}
