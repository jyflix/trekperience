import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/expenses.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/hand.dart';
import '../support/whole_app.dart';

/// Whole stories from the first tap to the last, often through several hands.
/// Nobody here knows more than what stands on the screen.
void main() {
  setUpAll(loadFonts);

  testWidgets('someone new looks around, takes four steps and is a member', (tester) async {
    final hand = await Hand.open(tester);
    for (var stop = 0; stop < 3; stop++) {
      await hand.tap('Next');
    }
    await hand.tap('Start');
    await _signUp(hand);
    await hand.sees('Three steps to\u00A0go');

    await hand.tap('Which trek should I do?');
    await hand.tap('A weekend');
    await hand.tap('Next');
    await hand.tap('Next');
    await hand.tap('A walk now and then');
    await hand.tap('The west');
    await hand.tap('In the plains');
    await hand.tap('Show my treks');
    await hand.sees('Start with Harishchandragad');
    await hand.tap('See Harishchandragad');
    await hand.sees('Get trail-ready to book');
    await hand.doesNotSee('Choose a date');
    await hand.back();
    await hand.tap('Close');

    await hand.tap('Explore');
    await hand.tap('Brahmatal, Garhwal');
    await hand.tap('Get trail-ready to book');
    await _takeTheSteps(hand);

    await hand.sees('Farida, you are a member now');
    expect(hand.read(roleProvider), Role.member);
    // On to what they came for, and back to the same page with another button.
    await hand.tap('Book Brahmatal');
    await hand.sees('When do you want to go?');
    await hand.back();
    await hand.sees('Choose a date');
    await hand.putDown();
  });

  testWidgets('two seats, from the date to the stamp in the passport', (tester) async {
    var now = testNow;
    final hand = await Hand.open(tester, clock: () => now);
    await hand.tap('Skip');
    await _signUp(hand);
    await _takeTheSteps(hand);
    await hand.tap('Start');
    await hand.back();

    // Two seats and an extra.
    await hand.tap('Explore');
    await hand.tap('Brahmatal, Garhwal');
    await hand.tap('Choose a date');
    await hand.tap('led by Stanzin Dolma');
    await hand.tap('Choose people');
    await hand.tap('Add your age');
    await hand.type('Age', '31');
    await hand.tap('Save');
    await hand.tap('Add someone else');
    await hand.type('Full name', 'Salma Khan');
    await hand.type('Age', '58');
    await hand.type('Phone', '9812345679');
    await hand.tap('Add to the booking');
    await hand.tap('Choose extras');
    await hand.sees('for both of you');
    await hand.tap('Rucksack offloading');
    await hand.tap('Look it over');
    await hand.sees('Demo payment. No money moves.');
    await hand.slide();
    await hand.sees('Booked');
    final booking = hand.read(myBookingsProvider).single;
    expect(booking.heads, 2);
    expect(booking.extras.offloading, isTrue);

    // The pass, the room and a shared bill.
    await hand.tap('Open pass');
    await hand.sees(booking.code);
    await hand.sees('Stamped');
    await hand.tap('Batch room');
    await hand.type('Write to the group', 'We reach Lohajung the evening before.');
    await hand.tap('Send');
    await hand.sees('We reach Lohajung the evening before.');
    await hand.back();
    await hand.tap('Shared bills');
    await hand.tap('Add a bill');
    await hand.type('How much?', '1800');
    await hand.type('What was it for?', 'Jeep from Karnaprayag');
    await hand.tap('Add ₹1,800');
    await hand.sees('Salma pays you');
    await hand.tap('Mark as paid');
    await hand.sees('Everyone is even');
    expect(hand.read(expensesForProvider(booking.id)), hasLength(2));
    await hand.back();
    await hand.back();
    await hand.back();

    // Too early, then on the day.
    await hand.become('Stanzin');
    await hand.tap('Roster');
    await hand.tap('Change batch');
    await hand.tap('15–19 Jan');
    await hand.sees('Farida Khan');
    await hand.sees('Salma Khan');
    await hand.sees('You can check people in from Fri, 15 Jan');
    await hand.doesNotSee('Scan passes');
    now = DateTime(2027, 1, 15, 11);
    await hand.wakePhone();
    await hand.tap('Scan passes');
    await hand.tap('Type a code instead');
    // The letters typed so far stand above this line, the keys below it.
    final keys = RegExp('^(It stands under the QR|Use TRK-)');
    for (final letter in booking.code.substring('TRK-'.length).split('')) {
      await hand.tap(letter, under: keys);
    }
    await hand.sees('Farida');
    await hand.back();

    // Off they go, without the others. The trek before was never closed.
    await hand.tap('Home');
    await hand.tap('Start with the 2 who are here');
    await hand.slide();
    await hand.sees('Day 1 on Brahmatal');
    await hand.tap('Over, and not closed yet');
    await hand.slide();
    await hand.doesNotSee('Still to close');

    await _comeBack(hand);
    await hand.sees('Day 1 of 5');
    await hand.tap(RegExp('^You,'));
    await hand.tap('Trips');
    await hand.tap('Your pass');
    await hand.sees('Checked in');
    await hand.back();
    await hand.back();

    // Home again, and the trek is closed.
    now = DateTime(2027, 1, 20, 9);
    await hand.wakePhone();
    await hand.become('Stanzin');
    await hand.tap('Everyone is down');
    await hand.slide();
    await _comeBack(hand);
    await hand.tap(RegExp('^You'));
    await hand.tap('Open your passport');
    await hand.tap('Open Brahmatal in your journal');
    await hand.tap('Certificate');
    await hand.sees('Farida Khan');
    await hand.putDown();
  });

  testWidgets('a walk on the sofa: start, top, flag, story, and no stamp for it', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    final stamps = hand.read(passportProvider).stamps.length;
    await hand.tap('Trail');
    await hand.tap('Another trek');
    await hand.type('Name, town or state', 'Harihar');
    await hand.tap('Harihar Fort');
    await hand.tap('Walk it here');
    await hand.sees('Simulated walk');
    await hand.tap('Simulated pace');
    await hand.tap('Simulated pace');
    await letSettle(tester, 15);
    await hand.tap('Plant the flag');
    for (var moment = 1; moment < 5; moment++) {
      await hand.tap('Moment $moment of 5');
    }
    await hand.sees('Simulated walk, 9 Jan 2027');
    await hand.tap('In the journal');
    await hand.sees('it does not count as walked');
    await hand.doesNotSee('Certificate');
    await hand.back();
    await hand.tap('Close');
    expect(hand.read(passportProvider).stamps, hasLength(stamps));
    expect(hand.read(myLogsProvider).where((log) => log.simulated), hasLength(1));
    await hand.putDown();
  });

  testWidgets('closing a booking that is paid does not lock anybody in', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.tap('Explore');
    await hand.type('Name, town, lake, fort', 'Gokarna');
    await hand.tap('Gokarna Coastal Trek, ');
    await hand.tap('Choose a date');
    await hand.tap('27 Feb');
    await hand.tap('Choose people');
    await hand.tap('Choose extras');
    await hand.tap('Look it over');
    await hand.slide();
    await hand.tap('Close');
    expect(hand.app.at, Routes.trips);
    await hand.sees('Gokarna');
    await hand.back();
    await hand.back();
    await hand.tap('Home');
    expect(hand.app.at, Routes.home);
    await hand.putDown();
  });

  testWidgets('ten places deep, every way back leads home', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);

    /// From one page to the next, and every page passed on the way.
    Future<List<String>> goDeep() async {
      final passed = <String>[];
      await hand.tap(RegExp('^You(,|\$)'));
      for (final next in [
        'Open your passport',
        'Open Kedarkantha in your journal',
        'Replay the walk',
        'In the journal',
        'The trek',
        'Your readiness',
        'Am I ready for Brahmatal?',
        'Open your pass',
        'Packing',
        'How to load it',
      ]) {
        passed.add(hand.app.at);
        // The story of a walk is turned page by page, and the way on is on the last.
        while (hand.app.at.startsWith('/recap') && hand.hears(next).isEmpty) {
          await hand.tap(RegExp(r'Moment \d of \d'));
        }
        await hand.tap(next);
        expect(hand.app.at, isNot(passed.last), reason: '"$next" leads nowhere');
      }
      return passed;
    }

    final passed = await goDeep();
    expect(passed, hasLength(10));
    for (final before in passed.reversed) {
      await hand.back();
      expect(hand.app.at, before);
    }

    expect(await goDeep(), passed);
    for (final before in passed.reversed) {
      expect(await hand.systemBack(), isTrue, reason: 'The app closes instead of showing $before');
      expect(hand.app.at, before);
    }
    // From another tab the gesture leads home first, and only then out.
    expect(await hand.systemBack(), isTrue);
    expect(hand.app.at, Routes.home);
    expect(await hand.systemBack(), isFalse);
    await hand.putDown();
  });
}

/// Gives a number, the demo code and a name. Ends at home.
Future<void> _signUp(Hand hand) async {
  await hand.tap('Use my mobile number');
  await hand.type('Mobile number', '9812345678');
  await hand.tap('Get a code');
  await hand.sees('Use 2580');
  await hand.type('Code, 4 digits', '2580');
  await hand.type('Name', 'Farida Khan');
  await hand.type('City', 'Lucknow');
  await hand.tap('Start as an explorer');
}

/// Hands the phone back to the one who signed up.
Future<void> _comeBack(Hand hand) async {
  await hand.openAccounts();
  await hand.tap('Sign out');
  await hand.tap('Use my mobile number');
  await hand.type('Mobile number', '9812345678');
  await hand.tap('Get a code');
  await hand.type('Code, 4 digits', '2580');
}

/// The three steps that are left after signing up, from any page that names the
/// next one.
Future<void> _takeTheSteps(Hand hand) async {
  await hand.tap('Add someone to call');
  await hand.type('Their name', 'Salma Khan');
  await hand.tap('Mother');
  await hand.type('Their mobile number', '9812345679');
  await hand.tap('Save');
  await hand.tap('Answer about your health');
  await hand.tap('Nothing to declare');
  await hand.tap('Not sure');
  await hand.tap('Save');
  await hand.tap('Make the trail promise');
  await hand.tap('Aadhaar');
  await hand.slide();
}
