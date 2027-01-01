import 'dart:io';

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/data/seed/people.dart' show Cast;
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/features/you/apply_role_screen.dart';
import 'package:trekperience/features/you/certificate_screen.dart';
import 'package:trekperience/features/you/edit_profile_screen.dart';
import 'package:trekperience/features/you/journal_entry_screen.dart';
import 'package:trekperience/features/you/journal_screen.dart';
import 'package:trekperience/features/you/passport_screen.dart';
import 'package:trekperience/features/you/photo_album.dart';
import 'package:trekperience/features/you/stamp_art.dart';
import 'package:trekperience/features/you/turning_stone.dart';
import 'package:trekperience/features/you/you_screen.dart';

import '../support/app.dart';

// Run with: flutter test test/shots/you_shot.dart
// Pictures of the you area, to build/shots/you_*.png.

class _Stamps extends ConsumerWidget {
  const _Stamps();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: const Color(0xFFF5EFE0),
    body: Wrap(
      children: [
        for (final trek in ref.watch(liveTreksProvider))
          StampMark(trek: trek, date: DateTime(2026, 5, 14), size: 190),
      ],
    ),
  );
}

Future<void> scroll(WidgetTester tester, double by) async {
  final page = find.byType(CustomScrollView).first;
  // In two goes: what draws itself looks where it is while the page moves.
  await tester.drag(page, Offset(0, 24 - by));
  await tester.pump();
  await tester.drag(page, const Offset(0, -24 - kTouchSlop));
  await letSettle(tester);
}

/// Pictures of a screen from its very first moment: one after each of the
/// [waits], in milliseconds.
Future<void> film(
  WidgetTester tester,
  Widget screen,
  String name,
  List<int> waits, {
  String as = 'u-ananya',
  bool dark = false,
}) async {
  final isUp = ValueNotifier(false);
  addTearDown(isUp.dispose);
  await pumpScreen(
    tester,
    ValueListenableBuilder(
      valueListenable: isUp,
      builder: (_, up, _) => up ? screen : const Scaffold(),
    ),
    as: as,
    dark: dark,
  );
  isUp.value = true;
  await tester.pump();
  await tester.pump();
  for (final (i, wait) in waits.indexed) {
    await tester.pump(Duration(milliseconds: wait));
    await shoot(tester, '${name}_$i');
  }
}

/// An album of scenes the app drew itself. There is no camera in a test.
class SampleAlbum extends PhotoAlbum {
  const SampleAlbum();

  static List<String> get photos => [
    for (var i = 0; i < 5; i++)
      if (File('build/shots/you_photo_$i.png') case final file when file.existsSync())
        file.absolute.path,
  ];

  @override
  Future<List<String>?> choose() async => photos;
}

/// Files only load in real time.
Future<void> loadPhotos(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump();
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('photos for the line', (tester) async {
    final store = await pumpScreen(tester, const SizedBox(), size: const Size(300, 380));
    for (final (i, trek) in store.read(liveTreksProvider).take(5).indexed) {
      await tester.pumpWidget(Diorama(scene: trek.scene, hour: 6.2 + i * 2.6));
      await shoot(tester, 'you_photo_$i');
    }
  });

  testWidgets('stamps', (tester) async {
    await pumpScreen(tester, const _Stamps(), size: const Size(1150, 980));
    await shoot(tester, 'you_stamps');
  });

  for (final (name, who) in [
    ('explorer', 'u-ishaan'),
    ('member', 'u-ananya'),
    ('leader', 'u-stanzin'),
    ('organiser', 'u-meera'),
    ('admin', 'u-kabir'),
    ('paused', 'u-pankaj'),
  ]) {
    testWidgets('you tab, $name', (tester) async {
      await pumpScreen(tester, const YouScreen(), as: who, tab: Routes.you);
      await shoot(tester, 'you_tab_$name');
      await scroll(tester, 560);
      await shoot(tester, 'you_tab_${name}_2');
    });
  }

  testWidgets('you tab, the stone turns', (tester) async {
    await pumpScreen(tester, const YouScreen(), tab: Routes.you);
    final stone = find.byType(TurningStone);
    await tester.tap(stone);
    await tester.pump();
    for (final (i, ms) in const [170, 90, 90].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'you_stone_turn_$i');
    }
    await letSettle(tester);
    await shoot(tester, 'you_stone_back');
  });

  testWidgets('passport, opening', (tester) async {
    await film(tester, const PassportScreen(), 'you_passport_open', const [
      200, 560, 110, 110, 110, 110, 110, 110, 110, 110, 160, 160, 160, 300, 300, 1400, //
    ]);
  });

  testWidgets('passport, a page in the hand', (tester) async {
    await pumpScreen(tester, const PassportScreen());
    await letSettle(tester, 4);
    final finger = await tester.startGesture(const Offset(340, 480));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-10, 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'you_passport_hand_0');
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(-10, 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'you_passport_hand_1');
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shoot(tester, 'you_passport_hand_2');
    await letSettle(tester);
    await shoot(tester, 'you_passport_hand_3');
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await letSettle(tester);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await letSettle(tester);
    await shoot(tester, 'you_passport_hand_4');
  });

  testWidgets('passport, all of it', (tester) async {
    for (final (name, who, dark) in [
      ('member', 'u-ananya', false),
      ('leader_dark', 'u-stanzin', true),
      ('empty', 'u-ishaan', false),
    ]) {
      await pumpScreen(tester, const PassportScreen(), as: who, dark: dark);
      await letSettle(tester, 3);
      for (var i = 0; i < 4; i++) {
        await shoot(tester, 'you_passport_${name}_$i');
        await scroll(tester, 640);
        await letSettle(tester);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('journal, walking up', (tester) async {
    await film(tester, const JournalScreen(), 'you_journal_walk', const [60, 700, 500, 500, 1400]);
  });

  testWidgets('journal', (tester) async {
    for (final (name, who, dark) in [
      ('member', 'u-ananya', false),
      ('leader_dark', 'u-stanzin', true),
      ('empty', 'u-pankaj', false),
      ('explorer', 'u-ishaan', false),
    ]) {
      await pumpScreen(tester, const JournalScreen(), as: who, dark: dark);
      await letSettle(tester);
      await shoot(tester, 'you_journal_$name');
      if (name == 'member') {
        await scroll(tester, 520);
        await shoot(tester, 'you_journal_${name}_2');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('journal, writing one down', (tester) async {
    await pumpScreen(tester, const JournalScreen());
    await letSettle(tester);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await letSettle(tester);
    await shoot(tester, 'you_journal_pick');
    await tester.tap(find.text('Kuari Pass').last);
    await letSettle(tester);
    await shoot(tester, 'you_journal_form');
    await tester.tap(find.text('Turned back'));
    await letSettle(tester);
    await shoot(tester, 'you_journal_form_2');
    await tester.tap(find.text('As well as you remember'));
    await letSettle(tester);
    await shoot(tester, 'you_journal_date');
  });

  for (final (name, dark, small) in [
    ('day', false, false),
    ('dark', true, false),
    ('small', false, true),
  ]) {
    testWidgets('entry, $name', (tester) async {
      final store = await pumpScreen(
        tester,
        const JournalEntryScreen(logId: 'lg-ananya-1'),
        dark: dark,
        size: small ? const Size(320, 640) : const Size(390, 844),
        textScale: small ? 1.6 : 1,
      );
      store
          .read(journalProvider.notifier)
          .update('lg-ananya-1', (log) => log.copyWith(photos: SampleAlbum.photos));
      await tester.pump();
      await loadPhotos(tester);
      await letSettle(tester);
      for (var i = 0; i < (small ? 6 : 4); i++) {
        await shoot(tester, 'you_entry_${name}_$i');
        await scroll(tester, small ? 480 : 620);
      }
    });
  }

  testWidgets('entry, photos drop in', (tester) async {
    await pumpScreen(
      tester,
      const JournalEntryScreen(logId: 'lg-ananya-2'),
      overrides: [photoAlbumProvider.overrideWithValue(const SampleAlbum())],
    );
    await scroll(tester, 250);
    await shoot(tester, 'you_entry_add_0');
    await tester.tap(find.text('Add photos'));
    await tester.pump();
    await loadPhotos(tester);
    for (var i = 1; i < 5; i++) {
      for (var f = 0; f < 9; f++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'you_entry_add_$i');
    }
    await letSettle(tester, 3);
    await tester.tap(find.bySemanticsLabel('Photo 2 of 5'));
    await letSettle(tester);
    await loadPhotos(tester);
    await shoot(tester, 'you_entry_photo');
  });

  testWidgets('entry, others', (tester) async {
    await pumpScreen(tester, const JournalEntryScreen(logId: 'nope'));
    await shoot(tester, 'you_entry_gone');
    await tester.pumpWidget(const SizedBox());
    final store = await pumpScreen(tester, const SizedBox());
    final back = store.read(myLogsProvider).firstWhere((log) => !log.finished);
    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester, JournalEntryScreen(logId: back.id));
    await shoot(tester, 'you_entry_back');
    await scroll(tester, 2400);
    await shoot(tester, 'you_entry_back_end');
    await tester.tap(find.text('Review this trek'));
    await letSettle(tester);
    await shoot(tester, 'you_entry_review');
  });

  testWidgets('certificate, drawing', (tester) async {
    await film(tester, const CertificateScreen(logId: 'lg-ananya-1'), 'you_certificate', const [
      900,
      1000,
      1000,
      800,
      700,
      900,
      560,
      110,
      500,
    ]);
  });

  testWidgets('certificate, others', (tester) async {
    await pumpScreen(
      tester,
      const CertificateScreen(logId: 'lg-ananya-3'),
      dark: true,
      still: true,
    );
    await shoot(tester, 'you_certificate_dark');
    await tester.pumpWidget(const SizedBox());
    await pumpScreen(
      tester,
      const CertificateScreen(logId: 'lg-ananya-1'),
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'you_certificate_small');
    await scroll(tester, 500);
    await shoot(tester, 'you_certificate_small_2');
    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester, const CertificateScreen(logId: 'lg-ananya-4'));
    await shoot(tester, 'you_certificate_none');
  });

  testWidgets('profile', (tester) async {
    for (final (name, who, dark, small, pages) in [
      ('member', 'u-ananya', false, false, 4),
      ('dark', 'u-stanzin', true, false, 3),
      ('explorer', 'u-ishaan', false, false, 2),
      ('organiser', 'u-meera', false, false, 1),
      ('small', 'u-ananya', false, true, 7),
    ]) {
      await pumpScreen(
        tester,
        const EditProfileScreen(),
        as: who,
        dark: dark,
        size: small ? const Size(320, 640) : const Size(390, 844),
        textScale: small ? 1.6 : 1,
      );
      for (var i = 0; i < pages; i++) {
        await shoot(tester, 'you_profile_${name}_$i');
        await scroll(tester, small ? 480 : 620);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('profile, changed', (tester) async {
    await pumpScreen(tester, const EditProfileScreen());
    await tester.enterText(find.byType(TextFormField).first, 'Ananya Deshmukh-Kulkarni');
    await tester.pump();
    await shoot(tester, 'you_profile_changed');
    await tester.enterText(find.byType(TextFormField).at(4), '5123');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await letSettle(tester);
    await shoot(tester, 'you_profile_wrong');
    await tester.binding.handlePopRoute();
    await letSettle(tester);
    await shoot(tester, 'you_profile_leave');
  });

  testWidgets('apply', (tester) async {
    final store = await pumpScreen(tester, const ApplyRoleScreen());
    await shoot(tester, 'you_apply_leader_0');
    await tester.tap(find.text('Organiser').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await shoot(tester, 'you_apply_brush');
    await letSettle(tester);
    await shoot(tester, 'you_apply_organiser_0');
    await scroll(tester, 620);
    await shoot(tester, 'you_apply_organiser_1');
    await tester.tap(find.text('Send application'));
    await letSettle(tester);
    await shoot(tester, 'you_apply_organiser_wrong');
    await scroll(tester, -900);
    await tester.tap(find.text('Trek leader').last);
    await letSettle(tester);
    await scroll(tester, 400);
    await tester.tap(find.textContaining('(BMC)'));
    await letSettle(tester);
    await shoot(tester, 'you_apply_leader_1');
    await tester.tap(find.text('Send application'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, 'you_apply_sent_0');
    await letSettle(tester);
    await shoot(tester, 'you_apply_sent_1');
    final id = store.read(approvalsProvider).first.id;
    store.read(sessionProvider.notifier).signInAs('u-kabir');
    store
        .read(approvalsProvider.notifier)
        .decide(id, false, 'Two seasons as a helper first, then write again.');
    store.read(sessionProvider.notifier).signInAs('u-ananya');
    await letSettle(tester);
    await shoot(tester, 'you_apply_refused');
    await tester.tap(find.text('Apply again'));
    await letSettle(tester);
    await tester.tap(find.text('Send application'));
    await letSettle(tester);
    final again = store.read(approvalsProvider).firstWhere((one) => one.isPending).id;
    store.read(sessionProvider.notifier).signInAs('u-kabir');
    store.read(approvalsProvider.notifier).decide(again, true);
    store.read(sessionProvider.notifier).signInAs('u-ananya');
    await letSettle(tester);
    await shoot(tester, 'you_apply_approved');
  });

  testWidgets('apply, others', (tester) async {
    for (final (name, who, dark, small, pages) in [
      ('dark', 'u-stanzin', true, false, 2),
      ('small', 'u-ishaan', false, true, 5),
      ('small_status', Cast.nikhil, false, true, 3),
      ('admin', 'u-kabir', false, false, 1),
    ]) {
      await pumpScreen(
        tester,
        const ApplyRoleScreen(),
        as: who,
        dark: dark,
        size: small ? const Size(320, 640) : const Size(390, 844),
        textScale: small ? 1.6 : 1,
      );
      for (var i = 0; i < pages; i++) {
        await shoot(tester, 'you_apply_${name}_$i');
        await scroll(tester, small ? 480 : 620);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('passport and journal, small', (tester) async {
    for (final (name, who, screen, pages) in const [
      ('passport', 'u-ananya', PassportScreen(), 7),
      ('passport_empty', 'u-ishaan', PassportScreen(), 2),
      ('journal', 'u-ananya', JournalScreen(), 4),
      ('journal_empty', 'u-ishaan', JournalScreen(), 2),
    ]) {
      await pumpScreen(
        tester,
        screen,
        as: who,
        size: const Size(320, 640),
        textScale: 1.6,
        still: true,
      );
      for (var i = 0; i < pages; i++) {
        await shoot(tester, 'you_small_${name}_$i');
        await scroll(tester, 480);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('you tab, arriving', (tester) async {
    await pumpScreen(tester, const YouScreen(), as: 'u-kabir', tab: Routes.you);
    await tester.tap(find.byType(TurningStone));
    await letSettle(tester);
    await shoot(tester, 'you_stone_back_admin');
  });

  for (final (name, who) in [
    ('explorer', 'u-ishaan'),
    ('member', 'u-ananya'),
    ('leader', 'u-stanzin'),
  ]) {
    testWidgets('you tab, dark, $name', (tester) async {
      await pumpScreen(
        tester,
        const YouScreen(),
        as: who,
        tab: Routes.you,
        dark: true,
        now: DateTime(2027, 1, 9, 21, 20),
      );
      await shoot(tester, 'you_tab_dark_$name');
      await scroll(tester, 560);
      await shoot(tester, 'you_tab_dark_${name}_2');
    });
  }

  for (final (name, who) in [
    ('member', 'u-ananya'),
    ('organiser', 'u-meera'),
    ('explorer', 'u-ishaan'),
  ]) {
    testWidgets('you tab, small, $name', (tester) async {
      await pumpScreen(
        tester,
        const YouScreen(),
        as: who,
        tab: Routes.you,
        size: const Size(320, 640),
        textScale: 1.6,
      );
      await shoot(tester, 'you_tab_small_$name');
      await scroll(tester, 470);
      await shoot(tester, 'you_tab_small_${name}_2');
      await scroll(tester, 470);
      await shoot(tester, 'you_tab_small_${name}_3');
    });
  }
}
