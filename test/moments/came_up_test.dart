import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/store/headcounts.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/trail_plan.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

const _out = 'ba-brahmatal-20270108';

/// Two quick taps on a button that leads on. The page, the question or the next
/// step comes up under the second one, and it may not count as an answer: this is
/// about calls for help, people who are missing and posts that are gone for good.
///
/// tapped_twice_test.dart has the buttons that change into another one.
void main() {
  setUpAll(loadFonts);

  Offset at(WidgetTester tester, Pattern words) =>
      tester.getCenter(find.textContaining(words).hitTestable().first);

  for (final pause in [70, 130]) {
    testWidgets('SOS is the page for SOS, and not the helplines ($pause ms)', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(Role.member));
      await hand.app.go(Routes.trail, 2);
      await pressTwice(tester, tester.getCenter(button('SOS').first), pause: pause);
      await letSettle(tester, 2);
      expect(hand.app.at, Routes.sos);
      await hand.putDown();
    });

    testWidgets('"Skip" on the very first page leads to signing in ($pause ms)', (tester) async {
      final hand = await Hand.open(tester);
      await hand.app.go(Routes.welcome, 2);
      await pressTwice(tester, at(tester, 'Skip'), pause: pause);
      await letSettle(tester, 2);
      expect(hand.app.at, Routes.signIn);
      await hand.putDown();
    });
  }

  testWidgets('the altitude check begins with no danger sign ticked', (tester) async {
    final hand = await Hand.open(tester, as: 'u-stanzin');
    await hand.app.go(Routes.field, 2);
    await pressTwice(tester, tester.getCenter(button('Altitude check').first), pause: 130);
    await letSettle(tester, 2);
    expect(hand.app.at, Routes.altitudeCheck);
    expect(find.textContaining('Go down now'), findsNothing);
    await hand.putDown();
  });

  for (final role in [Role.admin, Role.leader]) {
    testWidgets('${role.label}: "Answer the call" asks what is being done first', (tester) async {
      final hand = await Hand.open(tester, as: accountOf(role));
      final call = hand
          .read(incidentsProvider)
          .firstWhere((call) => call.batchId != null && call.status != IncidentStatus.resolved);
      if (call.status == IncidentStatus.raised) {
        hand.read(incidentsProvider.notifier).advance(call.id, IncidentStatus.acknowledged);
      }
      hand.app.router.push(Routes.incident(call.id)).ignore();
      await letSettle(tester, 2);
      await pressTwice(tester, at(tester, 'Answer the call'), pause: 240);
      await letSettle(tester, 2);
      final now = hand.read(incidentsProvider).firstWhere((other) => other.id == call.id);
      expect(now.status, IncidentStatus.acknowledged, reason: 'Nobody has said yet what is done');
      await hand.putDown();
    });
  }

  testWidgets('"Find out who is missing" shows the names before it notes them', (tester) async {
    final hand = await Hand.open(tester, as: 'u-stanzin');
    await hand.app.go(Routes.headcount(_out), 2);
    final before = hand.read(batchHeadcountsProvider(_out)).length;
    for (final name in const ['Aditya', 'Debjani']) {
      await hand.tap(RegExp('^$name .*not seen yet'));
    }
    await hand.tap('Just count');
    final more = find.bySemanticsLabel(RegExp('^Count one more'));
    for (var i = 0; i < 6; i++) {
      await press(tester, tester.getCenter(more));
      await frames(tester, 60);
    }
    await letSettle(tester, 1);
    await pressTwice(tester, at(tester, 'Find out who is missing'), pause: 130);
    await letSettle(tester, 2);
    expect(hand.read(batchHeadcountsProvider(_out)), hasLength(before));
    await hand.putDown();
  });

  testWidgets('"Delete this post" asks whether they are sure', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    final mine = hand
        .read(postsProvider)
        .firstWhere((post) => post.authorId == accountOf(Role.member));
    hand.app.router.push(Routes.post(mine.id)).ignore();
    await letSettle(tester, 2);
    await hand.tap('More about this post');
    await pressTwice(tester, at(tester, 'Delete this post'), pause: 140);
    await letSettle(tester, 2);
    expect([for (final post in hand.read(postsProvider)) post.id], contains(mine.id));
    await hand.putDown();
  });

  testWidgets('a walk begins where somebody says, and not where the thumb was', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member), gps: const _Gps());
    hand.read(chosenTrekProvider.notifier).choose('kedarkantha');
    await hand.app.go(Routes.trail, 2);
    await hand.tap('Track with GPS');
    await pressTwice(tester, at(tester, 'I asked, I may go'), pause: 100);
    await letSettle(tester, 3);
    expect(hand.read(liveTrekProvider).phase, LivePhase.idle);
    expect(find.text('Where are you starting?'), findsOneWidget);
    await hand.putDown();
  });

  testWidgets('no step of a booking is skipped', (tester) async {
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    hand.app.router.push(Routes.book('brahmatal', batchId: 'ba-brahmatal-20270131')).ignore();
    await letSettle(tester, 2);
    await pressTwice(tester, at(tester, 'Choose people'), pause: 130);
    await letSettle(tester, 2);
    expect(find.text('Look it over'), findsNothing);
    expect(find.text('Choose extras').hitTestable(), findsOneWidget);
    await hand.putDown();
  });
}

/// A GPS that works and has nothing to say yet.
class _Gps extends NoGps {
  const _Gps();

  @override
  Future<GpsTrouble?> prepare({bool toRecord = false}) async => null;

  @override
  Stream<Fix> watch({required String title, required String text}) => const Stream.empty();
}
