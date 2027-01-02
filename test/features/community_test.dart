import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/guard.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/photo_errand.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/community/buddies_screen.dart';
import 'package:trekperience/features/community/campfire_screen.dart';
import 'package:trekperience/features/community/compose_screen.dart';
import 'package:trekperience/features/community/draft.dart';
import 'package:trekperience/features/community/fire.dart';
import 'package:trekperience/features/community/photos.dart';
import 'package:trekperience/features/community/plans.dart';
import 'package:trekperience/features/community/post_card.dart';
import 'package:trekperience/features/community/post_screen.dart';
import 'package:trekperience/features/community/ride.dart';
import 'package:trekperience/features/community/seats.dart';
import 'package:trekperience/features/community/sky_strip.dart';
import 'package:trekperience/features/community/voice.dart';
import 'package:trekperience/features/community/writing.dart';

import '../support/whole_app.dart';

void main() {
  setUpAll(loadFonts);

  group('sharing', () {
    testWidgets('a story goes to the top of the fire with the scene that was painted', (
      tester,
    ) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      await app.go(Routes.campfire, 2);
      await tester.tap(find.text('What was the trail like?'));
      await letSettle(tester);
      await _chooseTrek(tester, 'a trek', 'Triund');
      await tester.tap(find.text('Snow'));
      await letSettle(tester);
      final sky = tester.getRect(find.byType(SkyStrip));
      // The far left of the strip is the last of the night.
      await tester.tapAt(sky.bottomLeft + const Offset(4, -20));
      await tester.enterText(find.byType(TextField), 'Knee deep above the tea stall.');
      await letSettle(tester, 1);
      await tester.tap(find.text('Share it at the fire'));
      await letSettle(tester, 4);

      final post = app.container.read(feedProvider).first;
      expect(post.text, 'Knee deep above the tea stall.');
      expect((post.kind, post.trekId, post.photo), (PostKind.story, 'triund', null));
      expect((post.scene!.air, post.scene!.hour), (Air.snow, SkyStrip.first));
      expect(app.at, Routes.campfire);
      expect(tester.widget<PostCard>(find.byType(PostCard).first).post.id, post.id);
    });

    testWidgets('works for a role that has no campfire tab', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-meera', still: true);
      await app.go(Routes.campfire, 2);
      app.router.push('${Routes.compose}?kind=question').ignore();
      await letSettle(tester);
      await tester.enterText(find.byType(TextField), 'Is the forest office open on Sunday?');
      await tester.tap(find.text('Ask at the fire'));
      await letSettle(tester);
      expect(find.byType(ComposeScreen), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CampfireScreen),
          matching: find.text('Is the forest office open on Sunday?'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
    });

    testWidgets('asks for what is missing instead of sending half a plan', (tester) async {
      final app = await pumpScreen(tester, const ComposeScreen());
      final before = app.read(feedProvider).length;
      await tester.tap(find.text('Share it at the fire'));
      await letSettle(tester, 1);
      expect(find.text('Write something first.'), findsOneWidget);

      await tester.tap(find.text('Buddy plan'));
      await letSettle(tester);
      await tester.enterText(find.byType(TextField), 'Meet at Shivajinagar.');
      await tester.tap(find.text('Share the plan'));
      await letSettle(tester, 1);
      expect(find.text('Where are you going?'), findsOneWidget);
      // Nobody should find company for a trail that is shut.
      await tester.enterText(find.byType(TextField).last, 'Kashmir Great Lakes');
      await letSettle(tester, 1);
      expect(find.text('No trek matches that.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Triund');
      await letSettle(tester, 1);
      await tester.tap(find.text('Triund').last);
      await letSettle(tester);
      expect(app.read(feedProvider), hasLength(before));

      await tester.tap(find.text('Share the plan'));
      await letSettle(tester, 3);
      final post = app.read(feedProvider).first;
      expect((post.kind, post.trekId, post.scene), (PostKind.buddy, 'triund', null));
      expect(post.buddy!.fromCity, 'Pune');
      expect(post.buddy!.date, DateTime(2027, 1, 16));
      expect(pushed, [Routes.campfire]);
    });

    testWidgets('a plan for a trek they have booked leaves the day before it starts', (
      tester,
    ) async {
      final app = await pumpScreen(tester, const ComposeScreen());
      final trip = app.read(nextTripProvider)!;
      await tester.tap(find.text('Buddy plan'));
      await letSettle(tester);
      await _chooseTrek(tester, 'which trek?', trip.trek.name);
      await tester.enterText(find.byType(TextField), 'Meet at Shivajinagar.');
      await tester.tap(find.text('Share the plan'));
      await letSettle(tester, 3);
      expect(app.read(feedProvider).first.buddy!.date, trip.batch.start.plusDays(-1));
    });

    testWidgets('a trip that is only for friends does not choose their day', (tester) async {
      final app = await pumpScreen(tester, const ComposeScreen());
      final trek = app.read(nextTripProvider)!.trek;
      for (final trip in app.read(myTripsProvider)) {
        if (trip.trek.id == trek.id && trip.isAhead(testNow)) {
          app.read(bookingsProvider.notifier).cancel(trip.booking.id);
        }
      }
      final batch = app
          .read(openBatchesForProvider(trek.id))
          .firstWhere((batch) => app.read(seatsLeftProvider(batch.id)) > 0);
      app
          .read(bookingsProvider.notifier)
          .book(
            batchId: batch.id,
            people: const [Participant(name: 'Farah Shaikh', age: 34)],
          );
      await tester.tap(find.text('Buddy plan'));
      await letSettle(tester);
      await _chooseTrek(tester, 'which trek?', trek.name);
      await tester.enterText(find.byType(TextField), 'Anybody from Pune?');
      await tester.tap(find.text('Share the plan'));
      await letSettle(tester, 3);
      expect(app.read(feedProvider).first.buddy!.date, nextSaturday(testNow));
    });

    testWidgets('the field is read out as the question, and nothing else', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, const ComposeScreen());
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(isTextField: true, label: 'What should the next group know?', hint: ''),
      );
      await pumpScreen(tester, const PostScreen(postId: 'po-solo'));
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(isTextField: true, label: 'Write an answer', hint: ''),
      );
      semantics.dispose();
    });

    testWidgets('leaving with something written asks first', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      await app.go(Routes.campfire);
      app.router.push(Routes.compose).ignore();
      await letSettle(tester);
      await tester.enterText(find.byType(TextField), 'Half a thought');
      await tester.pump();
      await tester.tap(_back);
      await letSettle(tester, 1);
      await tester.tap(find.text('Keep writing'));
      await letSettle(tester, 1);
      expect(find.text('Half a thought'), findsOneWidget);
      await tester.tap(_back);
      await letSettle(tester, 1);
      await tester.tap(find.text('Leave'));
      await letSettle(tester);
      expect(find.byType(ComposeScreen), findsNothing);

      // With nothing written there is nothing to ask.
      app.router.push(Routes.compose).ignore();
      await letSettle(tester);
      await tester.tap(_back);
      await letSettle(tester);
      expect(find.byType(ComposeScreen), findsNothing);
    });

    testWidgets('a photo the phone keeps to itself leads to painting', (tester) async {
      final photos = _Photos(const PhotoRefused(camera: false));
      await pumpScreen(
        tester,
        const ComposeScreen(),
        overrides: [photoSourceProvider.overrideWithValue(photos)],
      );
      await tester.tap(find.text('Add a photo'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Choose a photo'));
      await letSettle(tester, 1);
      expect(find.text('Your photos are closed to this app'), findsOneWidget);
      await tester.tap(find.text('Paint the view'));
      await letSettle(tester, 1);
      expect(find.text('Which trek?'), findsOneWidget);
    });

    testWidgets('a photo and the words come back when the phone ends the app behind the camera', (
      tester,
    ) async {
      final storage = MemoryJsonStore();
      final camera = [photoSourceProvider.overrideWithValue(const _Camera())];
      var app = await WholeApp.start(tester, as: 'u-ananya', storage: storage, overrides: camera);
      await app.go(Routes.campfire, 2);
      app.router.push(Routes.compose).ignore();
      await letSettle(tester);
      await _chooseTrek(tester, 'a trek', 'Triund');
      await tester.enterText(find.byType(TextField), 'The ridge at noon.');
      await letSettle(tester, 1);
      final picture = find.bySemanticsLabel('Change the picture');
      await Scrollable.ensureVisible(tester.element(picture), alignment: .5);
      await tester.pump();
      await tester.tap(picture);
      await letSettle(tester, 1);
      await tester.tap(find.text('Take a photo now'));
      await letSettle(tester, 1);

      await tester.pumpWidget(const SizedBox());
      app = await WholeApp.start(
        tester,
        storage: storage,
        overrides: [
          photoSourceProvider.overrideWithValue(const _Camera()),
          lostPhotosProvider.overrideWithValue((shelf) async => ['/${shelf.name}/noon.jpg']),
        ],
      );
      await letSettle(tester, 4);
      expect(app.at, Routes.compose);
      expect(find.text('The ridge at noon.'), findsOneWidget);
      expect(app.container.read(photoErrandProvider), isNull, reason: 'once is enough');
      await tester.tap(find.text('Share it at the fire'));
      await letSettle(tester, 4);
      final post = app.container.read(feedProvider).first;
      expect(
        (post.text, post.trekId, post.photo),
        ('The ridge at noon.', 'triund', '/campfire/noon.jpg'),
      );
    });

    testWidgets('a photo that turns up replaces the one before, and no day is made up', (
      tester,
    ) async {
      final photos = _Photos(const PhotoRefused(camera: true));
      final open = ValueNotifier(false);
      addTearDown(open.dispose);
      final app = await pumpScreen(
        tester,
        ValueListenableBuilder(
          valueListenable: open,
          builder: (_, isOpen, _) => isOpen ? const ComposeScreen() : const SizedBox(),
        ),
        overrides: [photoSourceProvider.overrideWithValue(photos)],
      );
      final plan = BuddyPlan(
        fromCity: 'Pune',
        date: testNow.plusDays(1),
        seats: 2,
        mode: BuddyPlan.modes.first,
      );
      final draft = Draft(
        plan: plan,
        picture: Picture.photo,
        photo: '/campfire/before.jpg',
      ).toJson();
      app.read(photoErrandProvider.notifier)
        ..leave(draft: {...draft, 'words': 'Who is coming?', 'dayChosen': false})
        ..found('/campfire/after.jpg');
      open.value = true;
      await letSettle(tester);
      expect(photos.forgotten, ['/campfire/before.jpg']);
      await tester.tap(find.text('Buddy plan'));
      await letSettle(tester);
      await _chooseTrek(tester, 'which trek?', app.read(nextTripProvider)!.trek.name);
      await tester.tap(find.text('Share the plan'));
      await letSettle(tester, 3);
      final post = app.read(feedProvider).first;
      expect(post.buddy!.date, app.read(nextTripProvider)!.batch.start.plusDays(-1));
      await tester.pumpWidget(const SizedBox());
      expect(photos.forgotten.last, '/campfire/after.jpg', reason: 'a plan has no photo');
    });

    testWidgets('a photo that comes after the page is closed is not kept', (tester) async {
      final photos = _SlowPhotos();
      await pumpScreen(
        tester,
        const ComposeScreen(),
        overrides: [photoSourceProvider.overrideWithValue(photos)],
      );
      await tester.tap(find.text('Add a photo'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Take a photo now'));
      await letSettle(tester, 1);
      await tester.pumpWidget(const SizedBox());
      photos.coming.complete(const PhotoPicked('/campfire/late.jpg'));
      await tester.pump();
      expect(photos.forgotten, ['/campfire/late.jpg']);
    });

    testWidgets('a post waits for a photo that is still on its way', (tester) async {
      final photos = _SlowPhotos();
      final app = await pumpScreen(
        tester,
        const ComposeScreen(),
        overrides: [photoSourceProvider.overrideWithValue(photos)],
      );
      await tester.enterText(find.byType(TextField), 'The ridge at noon.');
      await tester.tap(find.text('Add a photo'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Take a photo now'));
      await letSettle(tester, 1);
      await tester.tap(find.byType(SunButton));
      await letSettle(tester, 1);
      expect(app.read(feedProvider).first.text, isNot('The ridge at noon.'));

      photos.coming.complete(const PhotoPicked('/campfire/late.jpg'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Share it at the fire'));
      await letSettle(tester, 3);
      final post = app.read(feedProvider).first;
      expect((post.text, post.photo), ('The ridge at noon.', '/campfire/late.jpg'));
      expect(photos.forgotten, isEmpty);
    });

    testWidgets('a photo is shared, and its copy goes when the post does', (tester) async {
      final photos = _Photos(const PhotoPicked('/campfire/ridge.jpg'));
      final overrides = [photoSourceProvider.overrideWithValue(photos)];
      final app = await pumpScreen(tester, const ComposeScreen(), overrides: overrides);
      await tester.tap(find.text('Add a photo'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Take a photo now'));
      await letSettle(tester, 1);
      await tester.enterText(find.byType(TextField), 'The ridge at noon.');
      await tester.tap(find.text('Share it at the fire'));
      await letSettle(tester, 3);
      expect(app.read(feedProvider).first.photo, '/campfire/ridge.jpg');
      expect(photos.forgotten, isEmpty);

      await pumpScreen(tester, const ComposeScreen(), overrides: overrides);
      await tester.tap(find.text('Add a photo'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Take a photo now'));
      await letSettle(tester, 1);
      await tester.pumpWidget(const SizedBox());
      expect(photos.forgotten, ['/campfire/ridge.jpg'], reason: 'it was never shared');
    });
  });

  group('the fire', () {
    testWidgets('the filter shows one kind, and says so when there is none', (tester) async {
      final app = await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire);
      await tester.tap(find.text('Questions'));
      await letSettle(tester, 1);
      expect(
        tester.widgetList<PostCard>(find.byType(PostCard)).map((card) => card.post.kind).toSet(),
        {PostKind.question},
      );
      _as(app, 'u-kabir', () {
        for (final post in app.read(feedProvider)) {
          if (post.kind == PostKind.question) app.read(postsProvider.notifier).hide(post.id);
        }
      });
      await letSettle(tester, 1);
      expect(find.text('No questions right now'), findsOneWidget);
      await _bring(tester, find.text('Ask something'));
      await tester.tap(find.text('Ask something'));
      await letSettle(tester, 1);
      expect(pushed, ['${Routes.compose}?kind=question']);
    });

    testWidgets('closed by the admin: still to be read, not to be written', (tester) async {
      final app = await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire);
      _as(app, 'u-kabir', () {
        app.read(flagsProvider.notifier).set(app.read(flagsProvider).copyWith(campfireOpen: false));
      });
      await letSettle(tester);
      expect(find.text('The campfire is closed for now'), findsOneWidget);
      expect(find.text('What was the trail like?'), findsNothing);
      expect(find.byType(PostCard), findsWidgets);

      final post = await pumpScreen(tester, const PostScreen(postId: 'po-buddy-2'));
      _as(post, 'u-kabir', () {
        post
            .read(flagsProvider.notifier)
            .set(post.read(flagsProvider).copyWith(campfireOpen: false));
      });
      await letSettle(tester, 1);
      expect(find.byType(TextField), findsNothing);
      await _tapSeat(tester, 'Take a seat');
      expect(_plan(post, 'po-buddy-2').joined, isNot(contains('u-ananya')));
      expect(find.text('The campfire is closed for now. You can still read.'), findsOneWidget);
    });

    testWidgets('an explorer reads and says shabash, and hears how to get a voice', (tester) async {
      final app = await pumpScreen(
        tester,
        const CampfireScreen(),
        as: 'u-ishaan',
        tab: Routes.campfire,
      );
      expect(app.read(voiceProvider), Voice.notReady);
      expect(
        () => app.read(postsProvider.notifier).add(text: 'Hello'),
        throwsA(isA<PermissionDenied>()),
      );
      await tester.tap(find.text('Want to write here too?'));
      await letSettle(tester, 1);
      expect(pushed, [Routes.trailReady]);

      final post = await pumpScreen(tester, const PostScreen(postId: 'po-solo'), as: 'u-ishaan');
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Shabash'));
      await letSettle(tester);
      expect(post.read(postByIdProvider('po-solo'))!.shabash, contains('u-ishaan'));
      await tester.tap(find.text('Shabash'));
      await letSettle(tester);
      expect(post.read(postByIdProvider('po-solo'))!.shabash, isNot(contains('u-ishaan')));

      await pumpScreen(tester, const ComposeScreen(), as: 'u-ishaan');
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Finish the steps'), findsOneWidget);
    });

    test('burns higher the more was shared this week', () {
      expect(fireSize(0), lessThan(fireSize(3)));
      expect(fireSize(3), lessThan(fireSize(12)));
      expect(fireSize(500), lessThanOrEqualTo(1));
      expect(embers, lessThan(fireSize(0) + .001));
    });
  });

  group('one post', () {
    testWidgets('reported, taken down by an admin, and gone for everyone else', (tester) async {
      final app = await pumpScreen(tester, const PostScreen(postId: 'po-solo'));
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await letSettle(tester, 1);
      await tester.tap(find.text('Report this post'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Rude or hurtful'));
      await tester.pump();
      await tester.tap(find.text('Send the report'));
      await letSettle(tester, 1);
      expect(app.read(postByIdProvider('po-solo'))!.reports, {'u-ananya': 'Rude or hurtful'});
      expect(find.text('You reported this. A moderator will look at it.'), findsOneWidget);

      _as(app, 'u-kabir', () {
        expect(app.read(reportedPostsProvider).map((post) => post.id), contains('po-solo'));
        app.read(postsProvider.notifier).hide('po-solo');
      });
      await letSettle(tester, 1);
      expect(find.text('Nothing to read on this page'), findsOneWidget);
      expect(app.read(feedProvider).map((post) => post.id), isNot(contains('po-solo')));

      await pumpScreen(tester, const PostScreen(postId: 'po-tents'), as: 'u-kabir');
      expect(find.text('This post was taken down'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('its author can delete it, and nobody else is offered that', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      await app.go(Routes.campfire);
      app.router.push(Routes.post('po-packing')).ignore();
      await letSettle(tester);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).hitTestable());
      await letSettle(tester, 1);
      expect(find.text('Report this post'), findsNothing);
      await tester.tap(find.text('Delete this post'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Delete it'));
      await letSettle(tester);
      expect(app.container.read(postByIdProvider('po-packing')), isNull);
      expect(find.byType(PostScreen), findsNothing);
      expect(find.byType(CampfireScreen), findsOneWidget);
    });

    testWidgets('a long press in the feed opens the same menu', (tester) async {
      await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire, as: 'u-stanzin');
      await tester.longPress(find.textContaining('a hair dryer'));
      await letSettle(tester, 1);
      expect(find.text('Report this post'), findsOneWidget);
      expect(find.text('Delete this post'), findsNothing);
    });

    testWidgets('a comment appears under it and leaves the field empty', (tester) async {
      final app = await pumpScreen(tester, const PostScreen(postId: 'po-solo'));
      await tester.enterText(find.byType(TextField), '  Same tent, same jokes. ');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await letSettle(tester);
      expect(app.read(postByIdProvider('po-solo'))!.comments.last.text, 'Same tent, same jokes.');
      expect(find.text('Same tent, same jokes.'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    });
  });

  testWidgets('a half-written comment waits under its post', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya');
    await app.go(Routes.campfire);
    Future<void> open(String id) async {
      app.router.push(Routes.post(id)).ignore();
      await letSettle(tester);
    }

    Future<void> leave() async {
      await tester.binding.handlePopRoute();
      await letSettle(tester);
    }

    String typed() => tester.widget<TextField>(find.byType(TextField)).controller!.text;

    await open('po-solo');
    await tester.enterText(find.byType(TextField), 'Half a comment');
    await leave();
    await open('po-buddy-2');
    expect(typed(), isEmpty, reason: 'it belongs under the other post');
    await leave();
    await open('po-solo');
    expect(typed(), 'Half a comment');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await letSettle(tester);
    await leave();
    await open('po-solo');
    expect(typed(), isEmpty, reason: 'it was sent');
  });

  group('buddy plans', () {
    testWidgets('people sit down until it is full, and then nobody can', (tester) async {
      final app = await pumpScreen(tester, const PostScreen(postId: 'po-buddy-2'));
      await _tapSeat(tester, 'Take a seat');
      expect(_plan(app, 'po-buddy-2').joined, contains('u-ananya'));
      // The page went back up to the ride, to show who just climbed in.
      final riders = tester.widget<Ride>(find.byType(Ride)).riders;
      expect(riders.where((rider) => rider.me), hasLength(1));
      await _bring(tester, find.textContaining('You have a seat, and Anita is coming too.'));

      final others = app.read(usersProvider).where((user) => user.role == Role.member);
      for (final user in others) {
        if (_plan(app, 'po-buddy-2').seatsLeft == 0) break;
        _as(app, user.id, () {
          if (app.read(postByIdProvider('po-buddy-2'))!.authorId == user.id) return;
          app.read(postsProvider.notifier).joinBuddy('po-buddy-2');
        });
      }
      expect(_plan(app, 'po-buddy-2').seatsLeft, 0);

      app.read(sessionProvider.notifier).signInAs('u-stanzin');
      await letSettle(tester);
      expect(tester.widget<QuietButton>(_button('Full')).onPressed, isNull);
      expect(
        () => app.read(postsProvider.notifier).joinBuddy('po-buddy-2'),
        throwsA(isA<StoreRefusal>()),
      );

      app.read(sessionProvider.notifier).signInAs('u-ananya');
      await letSettle(tester);
      await _tapSeat(tester, 'Give up my seat');
      expect(_plan(app, 'po-buddy-2').seatsLeft, 1);
    });

    testWidgets('can be narrowed to one city, and the composer knows it', (tester) async {
      await pumpScreen(tester, const BuddiesScreen());
      await tester.tap(find.text('anywhere'));
      await letSettle(tester, 1);
      await tester.tap(find.text('Jaipur').last);
      await letSettle(tester, 1);
      expect(find.bySemanticsLabel(RegExp('^From Jaipur to ')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^From Delhi to ')), findsNothing);
      await tester.tap(find.text('Start your own plan'));
      await letSettle(tester, 1);
      expect(pushed, ['${Routes.compose}?kind=buddy&from=Jaipur']);
    });

    testWidgets('say so when there are none', (tester) async {
      final app = await pumpScreen(tester, const BuddiesScreen(), as: 'u-kabir');
      for (final post in app.read(feedProvider)) {
        if (post.buddy != null) app.read(postsProvider.notifier).hide(post.id);
      }
      await letSettle(tester, 1);
      expect(find.text('Nobody has a plan right now'), findsOneWidget);
    });

    test('are sorted by day, with a free seat before a full one', () {
      Post plan(String id, int day, {Set<String> joined = const {}}) => Post(
        id: id,
        kind: PostKind.buddy,
        authorId: 'u-omkar',
        text: id,
        at: testNow,
        buddy: BuddyPlan(
          fromCity: 'Pune',
          date: DateTime(2027, 1, day),
          seats: 1,
          mode: 'Bus',
          joined: joined,
        ),
      );
      final full = plan('full', 9, joined: {'u-anita'});
      final plans = [plan('later', 12), full, plan('today', 9), plan('gone', 8)];
      expect(upcomingPlans(plans, testNow).map((post) => post.id), ['today', 'full', 'later']);
      expect(seatOf(full, 'u-ananya', testNow), Seat.full);
      expect(seatOf(full, 'u-anita', testNow), Seat.taken);
      expect(seatOf(full, 'u-omkar', testNow), Seat.mine);
      expect(seatOf(plans.last, 'u-ananya', testNow), Seat.gone);
    });
  });

  group('small things', () {
    test('a phone number is noticed, dates and heights are not', () {
      expect(mentionsPhone('Call 98765 43210'), isTrue);
      expect(mentionsPhone('+91 98765-43210, after six'), isTrue);
      expect(mentionsPhone('15 Jan 2027, 3,810 m, 06:30'), isFalse);
    });

    test('the next Saturday is never today', () {
      expect(nextSaturday(DateTime(2027, 1, 9)), DateTime(2027, 1, 16));
      expect(nextSaturday(DateTime(2027, 1, 8)), DateTime(2027, 1, 9));
      expect(nextSaturday(DateTime(2027, 1, 10)), DateTime(2027, 1, 16));
    });

    test('names read as a sentence', () {
      expect(listed(['Anita']), 'Anita');
      expect(listed(['Anita', 'Rahul', 'Joel']), 'Anita, Rahul and Joel');
    });
  });

  group('every page fits', () {
    final pages = <String, Widget Function()>{
      'campfire': () => const CampfireScreen(),
      'compose': () => const ComposeScreen(),
      'buddies': () => const BuddiesScreen(),
      for (final id in ['po-bottle', 'po-solo', 'po-packing', 'po-buddy-1', 'po-tents'])
        id: () => PostScreen(postId: id),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      testWidgets(name, (tester) async {
        for (final who in ['u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir']) {
          for (final small in [false, true]) {
            await pumpScreen(
              tester,
              page(),
              as: who,
              dark: !small,
              still: small,
              size: small ? const Size(320, 640) : const Size(390, 844),
              textScale: small ? 1.6 : 1,
            );
            for (var i = 0; i < 6; i++) {
              await tester.drag(find.byType(CustomScrollView), const Offset(0, -380));
              await tester.pump(const Duration(milliseconds: 400));
            }
          }
        }
      });
    }

    testWidgets('compose, every kind, large text', (tester) async {
      final app = await pumpScreen(
        tester,
        const ComposeScreen(),
        size: const Size(320, 640),
        textScale: 1.6,
        still: true,
      );
      final name = app.read(trekByIdProvider('kashmir-great-lakes'))!.name;
      await _chooseTrek(tester, 'a trek', name);
      for (final kind in ['Question', 'Buddy plan', 'Story']) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
        await letSettle(tester, 1);
        await tester.tap(find.text(kind));
        await letSettle(tester, 1);
        // The trail is shut, so no plan may lead there.
        if (kind == 'Buddy plan') expect(find.text(name), findsNothing);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
        await letSettle(tester, 1);
      }
    });
  });
}

final _back = find.byIcon(Icons.arrow_back_rounded).hitTestable();

Finder _button(String label) => find.widgetWithText(QuietButton, label);

BuddyPlan _plan(ProviderContainer app, String id) => app.read(postByIdProvider(id))!.buddy!;

/// Does something as someone else, then hands the phone back.
void _as(ProviderContainer app, String userId, VoidCallback act) {
  final me = app.read(currentUserProvider)!.id;
  app.read(sessionProvider.notifier).signInAs(userId);
  act();
  app.read(sessionProvider.notifier).signInAs(me);
}

/// Scrolls down to something and puts it in the middle of the screen.
Future<void> _bring(WidgetTester tester, Finder what) async {
  for (var i = 0; i < 8 && what.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await letSettle(tester, 1);
}

Future<void> _tapSeat(WidgetTester tester, String label) async {
  await _bring(tester, find.text(label));
  await tester.tap(find.text(label));
  await letSettle(tester, 3);
}

/// Taps the word that stands for a trek and picks one.
Future<void> _chooseTrek(WidgetTester tester, String word, String trek) async {
  await _bring(tester, find.text(word));
  await tester.tap(find.text(word));
  await letSettle(tester, 1);
  await tester.enterText(find.byType(TextField).last, trek);
  await letSettle(tester, 1);
  await tester.tap(find.text(trek).last);
  await letSettle(tester);
}

/// A camera that stands in front of the app and never hands anything back.
class _Camera implements PhotoSource {
  const _Camera();

  @override
  Future<PhotoAnswer> take({required bool camera}) => Completer<PhotoAnswer>().future;

  @override
  Future<void> forget(String path) async {}
}

class _Photos implements PhotoSource {
  _Photos(this.answer);

  final PhotoAnswer answer;
  final forgotten = <String>[];

  @override
  Future<PhotoAnswer> take({required bool camera}) async => answer;

  @override
  Future<void> forget(String path) async => forgotten.add(path);
}

/// One that takes its time.
class _SlowPhotos extends _Photos {
  _SlowPhotos() : super(const PhotoRefused(camera: true));

  final coming = Completer<PhotoAnswer>();

  @override
  Future<PhotoAnswer> take({required bool camera}) => coming.future;
}
