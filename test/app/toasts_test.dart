import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/batch_room_screen.dart';
import 'package:trekperience/features/booking/room_composer.dart';

import '../support/hand.dart';
import '../support/whole_app.dart';

// A toast stays up for a while, and people do not wait for it to go.
void main() {
  setUpAll(loadFonts);

  testWidgets('the button of a toast still works when its page has gone', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.tap('Explore');
    await hand.tap('Brahmatal, Garhwal');
    await hand.tap('Compare with another trek');
    await hand.back();
    await hand.tap(RegExp('^You(,|\$)'));
    await hand.tap('Explore', under: 'Pick one more trek to compare with Brahmatal.');
    expect(hand.app.at, Routes.explore);

    await hand.tap('Kuari Pass, Garhwal');
    await hand.tap('Compare with another trek');
    await hand.back();
    await hand.tap('Compare');
    expect(hand.app.at, Routes.compare('brahmatal', 'kuari-pass'));
    await hand.back();
    expect(hand.app.at, Routes.explore);
    await hand.putDown();
  });

  group('undoes, one page further,', () {
    testWidgets('a trek that is no longer saved', (tester) async {
      final hand = await Hand.open(tester, as: DemoAccounts.member);
      await hand.tap(RegExp('^You,'));
      await hand.tap(RegExp('^Saved treks'));
      final before = hand.read(savedTreksProvider);
      await hand.tap(RegExp('^Remove .* from saved'));
      await hand.sees(RegExp('is no longer saved'));
      await hand.back();
      await hand.tap('Undo');
      expect(hand.read(savedTreksProvider), before);
      await hand.putDown();
    });

    testWidgets('a bag that has been emptied', (tester) async {
      final hand = await Hand.open(tester, as: DemoAccounts.member);
      await hand.tap(RegExp('^Packing, next, 8 of 22'));
      final before = hand.read(packingProvider('brahmatal')).packed;
      await hand.tap('Empty the bag');
      await hand.sees('The bag is empty again.');
      await hand.back();
      await hand.tap('Undo');
      expect(hand.read(packingProvider('brahmatal')).packed, before);
      await hand.putDown();
    });

    testWidgets('a draft that has been cleared', (tester) async {
      final hand = await Hand.open(tester, as: DemoAccounts.organiser);
      await hand.tap('Treks');
      await hand.tap('List a new trek');
      await hand.type('Name of the trek', 'Test Ridge');
      for (final page in ['Walk', 'Months', 'Safety', 'Words', 'Next: scene', 'Next: send']) {
        await hand.tap(page);
      }
      await hand.tap('Clear it and start again');
      await hand.sees('The page is empty again.');
      await hand.back();
      await hand.tap('Undo');
      expect(hand.read(studioDraftProvider).name, 'Test Ridge');
      await hand.putDown();
    });

    testWidgets('a photo that has been taken off the line', (tester) async {
      const walk = 'lg-ananya-2', photos = ['/none/a.jpg', '/none/b.jpg'];
      final hand = await Hand.open(tester, as: DemoAccounts.member);
      List<String> hanging() =>
          hand.read(journalProvider).firstWhere((log) => log.id == walk).photos;
      hand.app.container
          .read(journalProvider.notifier)
          .update(walk, (log) => log.copyWith(photos: photos));
      await hand.tap(RegExp('^You,'));
      hand.app.router.push(Routes.journalEntry(walk)).ignore();
      await letSettle(tester);
      await hand.tap('Photo 1 of 2');
      await hand.tap('Remove this photo');
      await hand.sees('Photo taken off the line.');
      expect(hanging(), photos.skip(1));
      await hand.back();
      await hand.tap('Undo');
      expect(hanging(), photos);
      await hand.putDown();
    });
  });

  testWidgets('a message in the room of a batch leaves the line to write in free', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.app.go(Routes.room(hand.read(nextTripProvider)!.batch.id), 2);
    showToast(tester.element(find.byType(BatchRoomScreen)), 'Copied.');
    await letSettle(tester, 1);
    final line = tester.getRect(find.byType(RoomFoot));
    expect(tester.getRect(find.byType(SnackBar)).bottom, lessThanOrEqualTo(line.top));
    await hand.putDown();
  });

  testWidgets('what one person can undo is not for whoever has the phone next', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.app.go(Routes.saved, 2);
    await hand.tap(RegExp('^Remove .* from saved'));
    final left = hand.read(savedTreksProvider);
    await hand.sees('Undo');
    hand.app.signInAs(accountOf(Role.leader));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SnackBar), findsNothing);
    hand.app.signInAs(DemoAccounts.member);
    await letSettle(tester);
    expect(hand.read(savedTreksProvider), left);
    await hand.putDown();
  });
}
