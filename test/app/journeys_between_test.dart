import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/incidents.dart';

import '../support/hand.dart';
import '../support/whole_app.dart';

/// Stories that need two people: one asks, another answers, on the same phone.
/// The stories of a single trekker are in journeys_test.dart.
void main() {
  setUpAll(loadFonts);

  testWidgets('an SOS is seen, answered and closed', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.tap('Trail');
    await hand.tap('SOS. Opens the emergency page');
    await hand.hold('Send an SOS', const Duration(seconds: 4));
    await hand.sees('The app has told nobody outside this phone.');
    await hand.back();
    await hand.sees('Nobody has seen it in the app yet');

    await hand.become('Kabir');
    await hand.sees('2 calls are not answered');
    await hand.tap('Safety');
    await hand.tap('Ananya Deshmukh');
    await hand.tap('I have seen it');
    await hand.tap('Help is on the way');
    await hand.tap('112 has been called');
    await hand.tap('Help is on the way', under: 'characters remaining');
    await hand.back();

    await hand.become('Ananya');
    await hand.tap('Trail');
    await hand.tap('Your SOS is open');
    await hand.sees('112 has been called');
    await hand.sees('Seen, done');
    await hand.back();

    await hand.become('Kabir');
    await hand.tap('Safety');
    await hand.tap('Ananya Deshmukh');
    await hand.tap('Close it');
    await hand.tap('Safe, and not alone');
    await hand.tap('Close it', under: 'characters remaining');
    await hand.sees('Closed, done');
    await hand.back();

    await hand.become('Ananya');
    await hand.tap('Trail');
    await hand.doesNotSee('Your SOS is open');
    await hand.tap('Home');
    await hand.tap(RegExp('^Notifications'));
    await hand.sees('Safe, and not alone');
    expect(hand.read(mySosProvider), isNull);
    await hand.putDown();
  });

  testWidgets('a batch that an organiser opens is there to be booked', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.organiser);
    await hand.tap('Batches');
    await hand.tap('New batch');
    await hand.tap('Pick any other trek');
    await hand.tap('Triund');
    await hand.tap('Sat, 10 Apr');
    await hand.tap('Open this batch');
    await hand.sees('None of 18 seats sold yet');

    await hand.become('Ananya');
    await hand.tap('Explore');
    await hand.type('Name, town, lake, fort', 'Triund');
    await hand.tap('Triund, Himachal');
    await hand.tap('Choose a date');
    await hand.sees('10 Apr');
    await hand.sees('18 seats left');
    await hand.putDown();
  });

  testWidgets('a trek goes from the studio over the desk into Explore', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.organiser);
    await hand.tap('Treks');
    await hand.tap('List a new trek');
    await hand.type('Name of the trek', 'Test Ridge');
    await hand.tap('Pick the state from a list');
    await hand.tap('Uttarakhand');
    await hand.type('Coordinates of the trailhead', '31.0783, 78.1847');
    await hand.tap('Garhwal');
    await hand.type('Village or place', 'Sankri');
    await hand.type('Height', '1950');
    await hand.type('District', 'Uttarkashi');
    await hand.sees('This page is complete');
    await hand.tap('Next: walk');
    await hand.type('Where the day ends', 'Sankri');
    await hand.type('Distance', '9.5');
    await hand.type('Hours on foot', '6');
    await hand.type('Height where the day ends', '1950');
    await hand.tap('Over a higher point');
    await hand.type('Its name', 'The Top');
    await hand.type('Its height', '3600');
    await hand.sees('This page is complete');
    await hand.tap('Next: months');
    await hand.tap('April');
    await hand.tap('Next: safety');
    await hand.type('What goes wrong here?', 'The stream rises after noon. Cross it before ten.');
    await hand.type('Where do these facts come from?', 'The range office in Sankri');
    await hand.tap('Pick the day you checked them');
    await hand.tap('OK');
    await hand.tap('Next: words');
    await hand.type('Why go, in one line', 'A short way to a long view');
    await hand.type('What it is like', 'Through oak and over grass to a ridge, and back by tea.');
    await hand.tap('Next: scene');
    await hand.tap('Next: send');
    await hand.type('What does it cost from?', '2500');
    await hand.tap('Send it to an admin');
    await hand.sees('Test Ridge is sent');
    await hand.tap('See your treks');

    await hand.become('Ananya');
    await hand.tap('Explore');
    await hand.type('Name, town, lake, fort', 'Test Ridge');
    await hand.doesNotSee('Test Ridge, Garhwal');

    await hand.become('Kabir');
    await hand.tap('Approvals');
    while (hand.hears('Test Ridge').isEmpty) {
      await hand.tap('Put it under the others');
    }
    await hand.tap('Approve');
    await hand.tap('Decided');
    await hand.sees('Test Ridge');

    await hand.become('Ananya');
    await hand.tap('Explore');
    await hand.type('Name, town, lake, fort', 'Test Ridge');
    await hand.tap('Test Ridge, Garhwal');
    await hand.sees('A short way to a long view');
    await hand.putDown();
  });

  testWidgets('a member applies to lead, and is a leader when they come back', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    await hand.tap(RegExp('^You,'));
    await hand.tap('Lead or organise treks');
    await hand.tap('Wilderness First Responder');
    await hand.type('A note for whoever decides', 'Two winters on Sahyadri forts.');
    await hand.tap('Send application');
    await hand.sees('Waiting for an admin');
    await hand.back();

    await hand.become('Kabir');
    await hand.tap('Approvals');
    while (hand.hears('Ananya Deshmukh').isEmpty) {
      await hand.tap('Put it under the others');
    }
    await hand.sees('Two winters on Sahyadri forts');
    await hand.tap('Approve');
    await hand.tap('Make them a trek leader');
    await letSettle(tester, 4);

    await hand.become('Ananya');
    await hand.sees('Ananya, you are a trek leader now');
    await hand.tap('Start');
    for (final tab in ['Roster', 'Field', 'Incidents', 'Home']) {
      await hand.tap(tab);
    }
    // Once is enough.
    await hand.become('Kabir');
    await hand.become('Ananya');
    await hand.doesNotSee('you are a trek leader now');
    await hand.putDown();
  });

  testWidgets('a post somebody reports comes down', (tester) async {
    final hand = await Hand.open(tester, as: DemoAccounts.member);
    const words = 'Well below zero at Brahmatal camp';
    await hand.tap('Campfire');
    await hand.tap('More about this post', under: words);
    await hand.tap('Report this post');
    await hand.tap('Rude or hurtful');
    await hand.tap('Send the report');
    await hand.sees('You reported this');

    await hand.become('Kabir');
    await hand.tap('reported posts');
    await hand.sees('Reported by Ananya Deshmukh');
    await hand.tap('Take it down', under: words);
    await hand.tap('Rude or hurtful to others');
    await hand.tap('Take it down', under: 'Rude or hurtful to others');
    await hand.sees('Taken down. Sneha has been told why.');
    await hand.back();

    await hand.become('Ananya');
    await hand.tap('Campfire');
    await hand.doesNotSee(words);
    await hand.putDown();
  });
}
