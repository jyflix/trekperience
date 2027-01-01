import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/features/community/buddies_screen.dart';
import 'package:trekperience/features/community/campfire_screen.dart';
import 'package:trekperience/features/community/post_screen.dart';

import '../support/app.dart';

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
}
