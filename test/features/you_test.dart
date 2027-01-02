import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/mobile_entry.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/photo_errand.dart';
import 'package:trekperience/data/store/reviews.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/you/apply_role_screen.dart';
import 'package:trekperience/features/you/certificate_screen.dart';
import 'package:trekperience/features/you/edit_profile_screen.dart';
import 'package:trekperience/features/you/helplines_screen.dart';
import 'package:trekperience/features/you/journal_entry_screen.dart';
import 'package:trekperience/features/you/journal_screen.dart';
import 'package:trekperience/features/you/passport_screen.dart';
import 'package:trekperience/features/you/photo_album.dart';
import 'package:trekperience/features/you/profile_draft.dart';
import 'package:trekperience/features/you/role_offer.dart';
import 'package:trekperience/features/you/seen_stamps.dart';
import 'package:trekperience/features/you/spotted_chips.dart';
import 'package:trekperience/features/you/stone_face.dart';
import 'package:trekperience/features/you/turned_back.dart';
import 'package:trekperience/features/you/you_screen.dart';

import '../support/whole_app.dart';

const _live = 'lg-ananya-1', _turnedBack = 'lg-ananya-4';

Trek trekOf(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

Future<void> reach(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 220, scrollable: find.byType(Scrollable).first);
  }
  await Scrollable.ensureVisible(tester.element(target), alignment: .4);
  await letSettle(tester, 1);
}

Future<void> reachAndTap(WidgetTester tester, Finder target) async {
  await reach(tester, target);
  await tester.tap(target);
  await letSettle(tester);
}

/// The text field under [label].
Finder fieldOf(String label) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is Entry && widget.label == label),
  matching: find.byType(TextFormField),
);

TrekLog logOf(ProviderContainer store, String id) =>
    store.read(journalProvider).firstWhere((log) => log.id == id);

AppUser me(ProviderContainer store) => store.read(currentUserProvider)!;

/// Hands over two photos without a gallery, [after] so many seconds.
class _TwoPhotos extends PhotoAlbum {
  const _TwoPhotos({this.after = 0});

  final int after;

  @override
  Future<List<String>?> choose() async {
    if (after > 0) await Future<void>.delayed(Duration(seconds: after));
    return const ['/none/a.jpg', '/none/b.jpg'];
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('a long name keeps its size on the stone and is written out below', (tester) async {
    const long = 'Venkatanarasimharajuvaripeta Subramaniam';
    final store = await pumpScreen(
      tester,
      const YouScreen(),
      size: const Size(320, 640),
      textScale: 1.6,
    );
    // Only in the bar that the header folds into.
    expect(find.text(me(store).name), findsOneWidget);
    store.read(usersProvider.notifier).updateMe((me) => me.copyWith(name: long));
    await letSettle(tester);
    expect(find.text(long), findsNWidgets(2));
    for (final word in [...long.split(' '), me(store).city]) {
      final line = find.descendant(of: find.byType(StoneFace), matching: find.text(word));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: line, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: word);
      // What a FittedBox around it makes of the size counts as well.
      final shrunk = paragraph.getTransformTo(tester.renderObject(find.byType(MaterialApp)));
      expect(
        paragraph.text.style!.fontSize! * shrunk.getMaxScaleOnAxis(),
        greaterThanOrEqualTo(10.5),
        reason: word,
      );
    }
  });

  testWidgets('a name fits the stone where the phone asks for bold text', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      boldText: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final store = await pumpScreen(tester, const YouScreen(), size: const Size(320, 640));
    // One of these is just as long as the room.
    for (var letters = 6; letters < 26; letters++) {
      final last = 'Ramachandrasekharanjaneyulu'.substring(0, letters);
      store.read(usersProvider.notifier).updateMe((me) => me.copyWith(name: 'Lakshmi $last'));
      await tester.pump();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.descendant(of: find.byType(StoneFace), matching: find.text(last)),
          matching: find.byType(RichText),
        ),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: last);
    }
  });

  testWidgets('the helplines say who answers in full, however large the letters', (tester) async {
    await pumpScreen(tester, const HelplinesScreen(), size: const Size(320, 640), textScale: 2);
    await tester.scrollUntilVisible(find.text('Ambulance'), 160);
    await letSettle(tester);
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('Ambulance'), matching: find.byType(RichText)),
    );
    expect(name.didExceedMaxLines, isFalse);
  });

  group('passport', () {
    testWidgets('strikes a new stamp once', (tester) async {
      final store = await pumpScreen(tester, const PassportScreen());
      await letSettle(tester, 6);
      expect(store.read(seenStampsProvider), isNotEmpty);
      expect(store.read(freshStampsProvider), isEmpty);
    });

    testWidgets('an explorer is shown the way to the first stamp', (tester) async {
      await pumpScreen(tester, const PassportScreen(), as: 'u-ishaan');
      await reachAndTap(tester, find.text('Get trail-ready'));
      expect(pushed, [Routes.trailReady]);
    });
  });

  group('journal', () {
    testWidgets('opens an entry', (tester) async {
      await pumpScreen(tester, const JournalScreen());
      await reachAndTap(tester, find.text('Dayara Bugyal').last);
      expect(pushed, [Routes.journalEntry('lg-ananya-2')]);
    });

    testWidgets('keeps notes as they are typed', (tester) async {
      final store = await pumpScreen(tester, const JournalEntryScreen(logId: _live));
      final notes = find.byType(EditableText);
      await reach(tester, notes);
      await tester.enterText(notes, 'The ridge at six, all pink.');
      await letSettle(tester);
      expect(logOf(store, _live).notes, 'The ridge at six, all pink.');
    });

    testWidgets('ticks what was spotted', (tester) async {
      final store = await pumpScreen(tester, const JournalEntryScreen(logId: _live));
      final before = logOf(store, _live).spotted;
      final trek = trekOf(logOf(store, _live).trekId);
      final name = trek.flora.firstWhere((name) => !before.contains(name));
      await reachAndTap(tester, find.text(commonName(name)));
      expect(logOf(store, _live).spotted, {...before, name});
    });

    testWidgets('photos go on the line', (tester) async {
      final store = await pumpScreen(
        tester,
        const JournalEntryScreen(logId: 'lg-ananya-2'),
        overrides: [photoAlbumProvider.overrideWithValue(const _TwoPhotos())],
      );
      await reachAndTap(tester, find.text('Add photos'));
      expect(logOf(store, 'lg-ananya-2').photos, hasLength(2));
    });

    testWidgets('photos go on the line when the page has been left meanwhile', (tester) async {
      final store = await pumpScreen(
        tester,
        const JournalEntryScreen(logId: 'lg-ananya-2'),
        overrides: [photoAlbumProvider.overrideWithValue(const _TwoPhotos(after: 2))],
      );
      await reachAndTap(tester, find.text('Add photos'));
      await tester.pumpWidget(UncontrolledProviderScope(container: store, child: const SizedBox()));
      await tester.pump(const Duration(seconds: 3));
      expect(logOf(store, 'lg-ananya-2').photos, hasLength(2));
      expect(store.read(photoErrandProvider), isNull);
    });

    testWidgets('photos still come when the phone ended the app behind the gallery', (
      tester,
    ) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      app.container.read(photoErrandProvider.notifier).leave(logId: 'lg-ananya-2');
      await tester.pump();
      final storage = app.container.read(jsonStoreProvider);
      await tester.pumpWidget(const SizedBox());
      final next = await WholeApp.start(
        tester,
        storage: storage,
        overrides: [
          lostPhotosProvider.overrideWithValue((shelf) async => ['/${shelf.name}/noon.jpg']),
        ],
      );
      await letSettle(tester, 4);
      expect(next.at, Routes.journalEntry('lg-ananya-2'));
      expect(logOf(next.container, 'lg-ananya-2').photos, ['/journal/noon.jpg']);
      expect(next.container.read(photoErrandProvider), isNull);
    });

    testWidgets('a deleted entry comes back whole, without paying twice', (tester) async {
      final store = await pumpScreen(tester, const JournalEntryScreen(logId: _live));
      final log = logOf(store, _live);
      final xp = me(store).xp;
      await reachAndTap(tester, find.text('Take it out of the journal'));
      expect(store.read(journalProvider).any((other) => other.id == _live), isFalse);
      store.read(journalProvider.notifier)
        ..restore(log)
        ..restore(log);
      expect(store.read(journalProvider).where((other) => other.id == _live), hasLength(1));
      expect(logOf(store, _live).toJson(), log.toJson());
      expect(me(store).xp, xp);
      await letSettle(tester, 6);
    });

    testWidgets('reviews the trek from the entry', (tester) async {
      final store = await pumpScreen(tester, const JournalEntryScreen(logId: 'lg-ananya-5'));
      List<Review> mine() => [
        for (final review in store.read(reviewsProvider))
          if (review.authorId == 'u-ananya' && review.trekId == logOf(store, 'lg-ananya-5').trekId)
            review,
      ];
      final row = find.textContaining(RegExp('^(Review this trek|Your review)\$'));
      await reachAndTap(tester, row);
      await tester.tap(find.bySemanticsLabel('4 stars'));
      await tester.pump();
      await tester.tap(find.textContaining(RegExp('^(Post|Change) review\$')));
      await letSettle(tester, 5);
      expect(mine().single.rating, 4);
    });

    testWidgets('an entry that is not theirs says so', (tester) async {
      await pumpScreen(tester, const JournalEntryScreen(logId: _live), as: 'u-stanzin');
      expect(find.text('This one is not here'), findsOneWidget);
    });

    test('turning back counts there and back, never more than the trek', () {
      for (final trek in catalogTreks) {
        for (final place in trek.waypoints.where((place) => place.km > 0)) {
          final part = turnedBackAt(trek, place);
          expect(part.distanceKm, lessThanOrEqualTo(trek.distanceKm), reason: trek.id);
          expect(part.maxAltitudeM, lessThanOrEqualTo(trek.high.altitudeM), reason: trek.id);
          expect(part.ascentM, greaterThanOrEqualTo(0));
        }
      }
    });
  });

  group('certificate', () {
    testWidgets('can be shared once the trek was finished', (tester) async {
      await pumpScreen(tester, const CertificateScreen(logId: _live));
      await letSettle(tester, 7);
      expect(find.text('Share the picture'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Ananya Deshmukh finished Kedarkantha')), findsOne);
    });

    testWidgets('says why there is none', (tester) async {
      await pumpScreen(tester, const CertificateScreen(logId: _turnedBack));
      expect(find.textContaining('You turned back on'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await pumpScreen(tester, const CertificateScreen(logId: 'nope'));
      expect(find.text('This walk is not in your journal.'), findsOneWidget);
    });
  });

  group('edit profile', () {
    testWidgets('saves what was changed and goes back', (tester) async {
      final store = await pumpScreen(tester, const EditProfileScreen());
      final before = me(store);
      await tester.enterText(fieldOf('City'), 'Nashik');
      await letSettle(tester, 1);
      await reachAndTap(tester, find.text('Partner'));
      await tester.enterText(fieldOf('Their mobile number'), '098765 43210');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await letSettle(tester, 5);
      expect(me(store).city, 'Nashik');
      expect(me(store).emergency!.relation, 'Partner');
      expect(mobileDigits(me(store).emergency!.phone), '9876543210');
      expect(me(store).fitness.toJson(), before.fitness.toJson());
      expect(pushed, [Routes.you]);
    });

    testWidgets('stops at a contact nobody can call', (tester) async {
      final store = await pumpScreen(tester, const EditProfileScreen());
      final before = me(store).toJson();
      await reach(tester, fieldOf('Their mobile number'));
      await tester.enterText(fieldOf('Their mobile number'), '98765');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await letSettle(tester);
      expect(find.text('That is 5 digits. A mobile number has 10.'), findsOneWidget);
      expect(me(store).toJson(), before);
    });

    testWidgets('asks before changes are lost', (tester) async {
      final store = await pumpScreen(tester, const EditProfileScreen());
      await tester.enterText(fieldOf('Name'), 'Anu');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await letSettle(tester);
      await tester.tap(find.text('Leave without saving'));
      await letSettle(tester);
      expect(me(store).name, 'Ananya Deshmukh');
      expect(pushed, [Routes.you]);
    });

    testWidgets('a run can be untimed again', (tester) async {
      final store = await pumpScreen(tester, const EditProfileScreen());
      expect(me(store).fitness.run5kMinutes, isNotNull);
      await reachAndTap(tester, find.text('I never timed one'));
      await tester.tap(find.text('Save'));
      await letSettle(tester, 5);
      expect(me(store).fitness.run5kMinutes, isNull);
    });

    testWidgets('a blood group can be taken back', (tester) async {
      final store = await pumpScreen(tester, const EditProfileScreen());
      expect(me(store).bloodGroup, 'B+');
      await reachAndTap(tester, find.text('Not sure'));
      await tester.tap(find.text('Save'));
      await letSettle(tester, 5);
      expect(me(store).bloodGroup, isNull);
    });

    testWidgets('a paused account changes nothing', (tester) async {
      await pumpScreen(tester, const EditProfileScreen(), as: 'u-pankaj');
      expect(find.text('Your account is paused'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
    });

    testWidgets('a draft nobody touched is not a change', (tester) async {
      final store = await pumpScreen(tester, const SizedBox());
      for (final user in store.read(usersProvider)) {
        final draft = ProfileDraft(user);
        expect(draft.isChanged, isFalse, reason: user.id);
        draft.dispose();
      }
    });
  });

  group('apply', () {
    testWidgets('from sending to being refused to leading', (tester) async {
      final store = await pumpScreen(tester, const ApplyRoleScreen());
      await reachAndTap(tester, find.textContaining('(BMC)'));
      await tester.tap(find.text('Send application'));
      await letSettle(tester);
      expect(find.text('Waiting for an admin'), findsOneWidget);
      Approval waiting() => store
          .read(approvalsProvider)
          .firstWhere((one) => one.userId == 'u-ananya' && one.isPending);
      expect(waiting().documents, ['Basic Mountaineering Course (BMC)']);

      void decide(bool approved, [String reason = '']) {
        final id = waiting().id;
        store.read(sessionProvider.notifier).signInAs('u-kabir');
        store.read(approvalsProvider.notifier).decide(id, approved, reason);
        store.read(sessionProvider.notifier).signInAs('u-ananya');
      }

      decide(false, 'Help on two more batches first.');
      await letSettle(tester);
      expect(find.text('Help on two more batches first.'), findsOneWidget);
      await tester.tap(find.text('Apply again'));
      await letSettle(tester);
      await tester.tap(find.text('Send application'));
      await letSettle(tester);
      expect(waiting().documents, ['Basic Mountaineering Course (BMC)']);

      decide(true);
      await letSettle(tester);
      expect(me(store).role, Role.leader);
      await tester.tap(find.text('Open your roster'));
      await letSettle(tester);
      expect(pushed, [Routes.roster]);
    });

    testWidgets('a half-filled one waits for whoever goes to look for a paper', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      Future<void> open() async {
        app.router.push(Routes.apply).ignore();
        await letSettle(tester);
      }

      await app.go(Routes.you);
      await open();
      await tester.tap(find.text('Organiser'));
      await letSettle(tester);
      await tester.enterText(fieldOf('The name you trade under'), 'Nubra Trails');
      await tester.enterText(fieldOf('A note for whoever decides'), 'Since 2019');
      await tester.binding.handlePopRoute();
      await letSettle(tester);
      expect(find.byType(ApplyRoleScreen), findsNothing);
      await open();
      expect(find.text('Nubra Trails'), findsOneWidget);
      expect(find.text('Since 2019'), findsOneWidget);
    });

    testWidgets('an organiser needs a company name', (tester) async {
      final store = await pumpScreen(tester, const ApplyRoleScreen(), as: 'u-stanzin');
      await tester.tap(find.text('Send application'));
      await letSettle(tester);
      expect(find.text('Trekkers need a name to look for.'), findsOneWidget);
      await tester.enterText(fieldOf('The name you trade under'), 'Nubra Trails');
      await tester.pump();
      await tester.tap(find.text('Send application'));
      await letSettle(tester);
      final sent = store.read(myApprovalsProvider).first;
      expect(sent.company, 'Nubra Trails');
      expect(sent.kind, ApprovalKind.organiserRole);
    });

    test('says what an organiser gives up', () {
      final swap = roleSwap(Role.member, Role.organiser);
      expect(swap.closes, contains('Book seats on treks'));
      expect(swap.opens, contains('Open batches and set their price'));
      expect(roleSwap(Role.member, Role.leader).closes, isEmpty);
    });
  });

  group('every page', () {
    final pages = <String, Widget>{
      'you': const YouScreen(),
      'passport': const PassportScreen(),
      'journal': const JournalScreen(),
      'entry': const JournalEntryScreen(logId: _live),
      'entry, turned back': const JournalEntryScreen(logId: _turnedBack),
      'entry, missing': const JournalEntryScreen(logId: 'nope'),
      'certificate': const CertificateScreen(logId: _live),
      'certificate, none': const CertificateScreen(logId: _turnedBack),
      'profile': const EditProfileScreen(),
      'apply': const ApplyRoleScreen(),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      testWidgets('$name holds on a small phone with large text and no motion', (tester) async {
        final semantics = tester.ensureSemantics();
        for (final who in const ['u-ananya', 'u-ishaan', 'u-stanzin', 'u-meera', 'u-kabir']) {
          for (final dark in [false, true]) {
            await pumpScreen(
              tester,
              page,
              as: who,
              dark: dark,
              size: const Size(320, 640),
              textScale: 1.6,
              still: true,
            );
            for (var i = 0; i < 12; i++) {
              expect(tester.takeException(), isNull, reason: '$who, dark $dark, part $i');
              await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, -400),
                warnIfMissed: false,
              );
              await letSettle(tester, 1);
            }
            await tester.pumpWidget(const SizedBox());
          }
        }
        semantics.dispose();
      });
    }
  });
}
