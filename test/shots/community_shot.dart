import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/community/buddies_screen.dart';
import 'package:trekperience/features/community/campfire_screen.dart';
import 'package:trekperience/features/community/compose_screen.dart';
import 'package:trekperience/features/community/photos.dart';
import 'package:trekperience/features/community/post_screen.dart';

import '../support/whole_app.dart';

const _small = Size(320, 640);

void main() {
  setUpAll(loadFonts);

  testWidgets('campfire', (tester) async {
    await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire);
    await shoot(tester, 'community_campfire');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -560));
    await letSettle(tester, 1);
    await shoot(tester, 'community_campfire_2');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -640));
    await letSettle(tester, 1);
    await shoot(tester, 'community_campfire_3');
  });

  testWidgets('campfire, blown on', (tester) async {
    await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire);
    await tester.tapAt(const Offset(205, 250));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'community_fire_poked');
    await letSettle(tester, 2);
    final drag = await tester.startGesture(const Offset(195, 500));
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, 11));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await shoot(tester, 'community_fire_breath');
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, 14));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await shoot(tester, 'community_fire_leap');
    await drag.up();
    for (var i = 0; i < 18; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'community_fire_after');
    await letSettle(tester, 1);
  });

  testWidgets('campfire, other eyes', (tester) async {
    await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire, dark: true);
    await shoot(tester, 'community_campfire_dark');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -760));
    await letSettle(tester, 1);
    await shoot(tester, 'community_campfire_dark_2');

    final app = await pumpScreen(
      tester,
      const CampfireScreen(),
      tab: Routes.campfire,
      as: 'u-ishaan',
    );
    await shoot(tester, 'community_campfire_explorer');
    app.read(sessionProvider.notifier).signInAs('u-kabir');
    app.read(flagsProvider.notifier).set(app.read(flagsProvider).copyWith(campfireOpen: false));
    app.read(sessionProvider.notifier).signInAs('u-ananya');
    await letSettle(tester, 3);
    await shoot(tester, 'community_campfire_closed');
  });

  testWidgets('campfire, small', (tester) async {
    await pumpScreen(
      tester,
      const CampfireScreen(),
      tab: Routes.campfire,
      size: _small,
      textScale: 1.6,
    );
    await shoot(tester, 'community_campfire_small');
    for (var i = 2; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -480));
      await letSettle(tester, 1);
      await shoot(tester, 'community_campfire_small_$i');
    }
  });

  testWidgets('buddies', (tester) async {
    await pumpScreen(tester, const BuddiesScreen());
    await shoot(tester, 'community_buddies');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -620));
    await letSettle(tester, 1);
    await shoot(tester, 'community_buddies_2');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -620));
    await letSettle(tester, 1);
    await shoot(tester, 'community_buddies_3');
  });

  testWidgets('a seat, taken and given back', (tester) async {
    await pumpScreen(tester, const BuddiesScreen());
    final button = find.text('Take a seat').hitTestable();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -820));
    await letSettle(tester, 1);
    await shoot(tester, 'community_seat_0');
    await tester.tap(button.first);
    await tester.pump();
    for (final (i, ms) in const [380, 140, 160, 220, 300].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'community_seat_${i + 1}');
    }
    await letSettle(tester);
    await shoot(tester, 'community_seat_6');
    await tester.tap(find.text('Give up my seat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await shoot(tester, 'community_seat_7');
    await letSettle(tester);
  });

  testWidgets('posts', (tester) async {
    for (final (name, id, who) in const [
      ('story', 'po-bottle', 'u-ananya'),
      ('question', 'po-solo', 'u-ananya'),
      ('plan', 'po-buddy-2', 'u-ananya'),
      ('plain', 'po-packing', 'u-ananya'),
      ('hidden', 'po-tents', 'u-kabir'),
      ('missing', 'po-tents', 'u-ishaan'),
    ]) {
      await pumpScreen(tester, PostScreen(postId: id), as: who);
      await shoot(tester, 'community_post_$name');
      if (name == 'missing') break;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
      await letSettle(tester, 1);
      await shoot(tester, 'community_post_${name}_2');
    }
  });

  testWidgets('compose', (tester) async {
    await pumpScreen(tester, const ComposeScreen());
    await shoot(tester, 'community_compose');
    await _choose(tester, 'a trek', 'Triund');
    for (final (i, ms) in const [300, 500, 400].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'community_compose_sun_$i');
    }
    await letSettle(tester);
    await shoot(tester, 'community_compose_trek');
    final strip = find.bySemanticsLabel('Time of day');
    await tester.tapAt(tester.getRect(strip).bottomRight - const Offset(70, 20));
    await tester.tap(find.text('Snow'));
    await letSettle(tester, 1);
    await tester.enterText(find.byType(TextField), _story);
    await letSettle(tester, 1);
    await shoot(tester, 'community_compose_written');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await letSettle(tester, 1);
    await shoot(tester, 'community_compose_written_2');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await letSettle(tester, 1);
    await tester.tap(find.bySemanticsLabel('Change the picture'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_compose_picture');
  });

  testWidgets('compose, other kinds', (tester) async {
    await pumpScreen(tester, const ComposeScreen());
    await tester.tap(find.text('Question'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_compose_question');
    await tester.enterText(find.byType(TextField), 'Do the buses to Sankri run in the snow?');
    await tester.tap(find.text('Buddy plan'));
    await letSettle(tester);
    await shoot(tester, 'community_compose_plan');
    await tester.tap(find.text('Bus'));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 190));
      await shoot(tester, 'community_compose_plan_bus_$i', scale: 1);
    }
    await letSettle(tester);
    await _choose(tester, 'which trek?', 'Kedarkantha');
    await letSettle(tester);
    await shoot(tester, 'community_compose_plan_trek');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await letSettle(tester, 1);
    await shoot(tester, 'community_compose_plan_2');
  });

  testWidgets('from writing to the fire', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya');
    await app.go(Routes.campfire, 3);
    app.router.push(Routes.compose);
    await letSettle(tester);
    await _choose(tester, 'a trek', 'Triund');
    await letSettle(tester);
    await tester.enterText(find.byType(TextField), _story);
    tester.testTextInput.hide();
    await letSettle(tester, 1);
    await tester.tap(find.text('Share it at the fire'));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      await shoot(tester, 'community_way_$i', scale: .8);
    }
    await letSettle(tester, 3);
    await shoot(tester, 'community_way_end');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -420));
    await letSettle(tester, 1);
    await shoot(tester, 'community_way_card');
  });

  testWidgets('from the feed to the post', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya');
    await app.go(Routes.campfire, 2);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -560));
    await letSettle(tester, 1);
    await tester.tap(find.textContaining('Well below zero'));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 70));
      await shoot(tester, 'community_open_$i', scale: 1);
    }
    await letSettle(tester);
    app.router.pop();
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 90));
      await shoot(tester, 'community_shut_$i', scale: 1);
    }
    await letSettle(tester, 1);
  });

  testWidgets('a photo', (tester) async {
    // The picture of the fire will do as a photo.
    await pumpScreen(tester, const CampfireScreen());
    await shoot(tester, 'community_photo_source');
    const source = PhotoPicked('build/shots/community_photo_source.png');
    await pumpScreen(
      tester,
      const ComposeScreen(),
      overrides: [photoSourceProvider.overrideWithValue(const _OnePhoto(source))],
    );
    await tester.tap(find.text('Add a photo'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_photo_ask');
    await tester.runAsync(() async {
      await tester.tap(find.text('Choose a photo'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.enterText(find.byType(TextField), _story);
    await letSettle(tester, 1);
    await shoot(tester, 'community_photo_compose');
    await pumpScreen(
      tester,
      const ComposeScreen(),
      overrides: [
        photoSourceProvider.overrideWithValue(const _OnePhoto(PhotoRefused(camera: true))),
      ],
    );
    await tester.tap(find.text('Add a photo'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Take a photo now'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_photo_refused');
  });

  testWidgets('sheets and quiet states', (tester) async {
    Future<void> menu(String as, String id) async {
      await pumpScreen(tester, PostScreen(postId: id), as: as);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await letSettle(tester, 1);
    }

    await menu('u-kabir', 'po-permits');
    await shoot(tester, 'community_sheet_menu');
    await tester.tap(find.text('Report this post'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Something else'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_sheet_report');
    await menu('u-ananya', 'po-packing');
    await tester.tap(find.text('Delete this post'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_sheet_delete');

    await pumpScreen(tester, const ComposeScreen());
    await tester.tap(find.text('Buddy plan'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Pune'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_sheet_city');
    await pumpScreen(tester, const BuddiesScreen());
    await tester.tap(find.text('anywhere'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_sheet_from');
    await pumpScreen(tester, const BuddiesScreen(), as: 'u-ishaan');
    await tester.tap(find.text('Start your own plan'));
    await letSettle(tester, 1);
    await shoot(tester, 'community_sheet_steps');

    final app = await pumpScreen(tester, const CampfireScreen(), tab: Routes.campfire);
    app.read(sessionProvider.notifier).signInAs('u-kabir');
    for (final post in app.read(feedProvider)) {
      if (post.kind != PostKind.story) app.read(postsProvider.notifier).hide(post.id);
    }
    app.read(sessionProvider.notifier).signInAs('u-ananya');
    await letSettle(tester, 1);
    await tester.tap(find.text('Questions'));
    await letSettle(tester, 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await letSettle(tester, 1);
    await shoot(tester, 'community_none_questions');
    final quiet = await pumpScreen(tester, const BuddiesScreen(), as: 'u-kabir');
    for (final post in quiet.read(feedProvider)) {
      if (post.kind == PostKind.buddy) quiet.read(postsProvider.notifier).hide(post.id);
    }
    await letSettle(tester);
    await shoot(tester, 'community_none_buddies');
    await pumpScreen(tester, const ComposeScreen(), as: 'u-ishaan');
    await shoot(tester, 'community_compose_explorer');
    await pumpScreen(tester, const PostScreen(postId: 'po-buddy-2'), as: 'u-ishaan');
    await shoot(tester, 'community_post_explorer');
  });

  testWidgets('shabash', (tester) async {
    await pumpScreen(tester, const PostScreen(postId: 'po-solo'), as: 'u-ishaan');
    await tester.tap(find.text('Shabash'));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 90));
      await tester.pump(const Duration(milliseconds: 90));
      await shoot(tester, 'community_clap_$i');
    }
    await letSettle(tester);
  });

  testWidgets('small', (tester) async {
    for (final (name, screen) in <(String, Widget)>[
      ('compose', const ComposeScreen()),
      ('buddies', const BuddiesScreen()),
      ('story', const PostScreen(postId: 'po-bottle')),
      ('plan', const PostScreen(postId: 'po-buddy-2')),
      ('question', const PostScreen(postId: 'po-solo')),
    ]) {
      await pumpScreen(tester, screen, size: _small, textScale: 1.6, still: true);
      await shoot(tester, 'community_small_$name');
      for (var i = 2; i < 5; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
        await letSettle(tester, 1);
        await shoot(tester, 'community_small_${name}_$i');
      }
    }
  });

  testWidgets('dark', (tester) async {
    for (final (name, screen) in <(String, Widget)>[
      ('compose', const ComposeScreen()),
      ('buddies', const BuddiesScreen()),
      ('story', const PostScreen(postId: 'po-bottle')),
      ('plan', const PostScreen(postId: 'po-buddy-2')),
      ('question', const PostScreen(postId: 'po-solo')),
    ]) {
      await pumpScreen(tester, screen, dark: true);
      if (name == 'compose') {
        await _choose(tester, 'a trek', 'Triund');
        await letSettle(tester);
      }
      await shoot(tester, 'community_dark_$name');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -560));
      await letSettle(tester, 1);
      await shoot(tester, 'community_dark_${name}_2');
    }
  });
}

/// A phone with one photo in it.
class _OnePhoto implements PhotoSource {
  const _OnePhoto(this.answer);

  final PhotoAnswer answer;

  @override
  Future<PhotoAnswer> take({required bool camera}) async => answer;

  @override
  Future<void> forget(String path) async {}
}

const _story =
    'Snow from the last bend to the top, packed hard by nine. We turned back at the tea stall '
    'because two of us had no spikes. Carry them, whatever the forecast says.';

/// Taps the word that stands for a trek and picks one.
Future<void> _choose(WidgetTester tester, String word, String trek) async {
  await tester.ensureVisible(find.text(word));
  await tester.pump();
  await tester.tap(find.text(word));
  await letSettle(tester, 1);
  await tester.enterText(find.byType(TextField).last, trek);
  await letSettle(tester, 1);
  await tester.tap(find.text(trek).last);
  await tester.pump();
}
