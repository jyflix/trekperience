import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/review_sheet.dart';
import 'package:trekperience/common/stone_badge.dart';
import 'package:trekperience/common/trek_picker.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/milestone.dart';
import 'package:trekperience/data/store/treks.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  Widget page(Widget Function(BuildContext context, WidgetRef ref) builder) => Scaffold(
    body: SafeArea(child: Consumer(builder: (context, ref, _) => builder(context, ref))),
  );

  group('a stone', () {
    testWidgets('keeps a trek with the heart on its shoulder', (tester) async {
      final store = await pumpScreen(
        tester,
        page((_, ref) => Center(child: TrekStone(trek: ref.watch(liveTreksProvider).first))),
      );
      final trek = store.read(liveTreksProvider).first;
      final was = store.read(savedTreksProvider).contains(trek.id);
      final stone = tester.getRect(find.byType(TrekStone));

      // Anywhere in the corner a finger can hit, and not only on the picture.
      await tester.tapAt(stone.topRight + const Offset(-43, 43));
      await tester.pump();
      expect(store.read(savedTreksProvider).contains(trek.id), !was);
      await tester.tapAt(stone.topRight + const Offset(-3, 3));
      await tester.pump();
      expect(store.read(savedTreksProvider).contains(trek.id), was);
      expect(pushed, isEmpty);

      await tester.tapAt(stone.center);
      await letSettle(tester, 1);
      expect(pushed, hasLength(1));
    });

    testWidgets('has no heart where there is nothing to keep', (tester) async {
      await pumpScreen(
        tester,
        page(
          (_, ref) =>
              Center(child: TrekStone(trek: ref.watch(liveTreksProvider).first, canSave: false)),
        ),
      );
      expect(find.byType(StoneHeart), findsNothing);
    });

    for (final (width, letters) in const [(133.0, 1.6), (153.0, 1.0), (158.0, 1.6), (173.0, 1.0)]) {
      testWidgets('$width wide, letters at $letters: name, unit and peaks are whole', (
        tester,
      ) async {
        await pumpScreen(
          tester,
          textScale: letters,
          size: const Size(390, 9000),
          page(
            (_, ref) => SingleChildScrollView(
              child: Wrap(
                children: [
                  for (final trek in ref.watch(liveTreksProvider))
                    TrekStone(trek: trek, width: width, height: 252),
                ],
              ),
            ),
          ),
        );
        for (final stone in tester.widgetList<TrekStone>(find.byType(TrekStone))) {
          final here = find.byWidget(stone);
          final name = find.descendant(of: here, matching: find.text(stone.trek.name));
          final height = find.descendant(of: here, matching: find.byType(AltitudeFigure));
          final peaks = find.descendant(of: here, matching: find.byType(Peaks));
          for (final text in [name, height]) {
            final lines = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            );
            expect(lines.didExceedMaxLines, isFalse, reason: stone.trek.name);
          }
          expect(
            tester.getRect(height).overlaps(tester.getRect(peaks)),
            isFalse,
            reason: stone.trek.name,
          );
        }
      });
    }

    testWidgets('has room for a long note in a narrow arch', (tester) async {
      await pumpScreen(
        tester,
        textScale: 1.6,
        page(
          (_, ref) => Center(
            child: TrekStone(
              trek: ref.watch(liveTreksProvider).first,
              width: 140,
              height: 250,
              note: 'Starts on Sat, 23 January',
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a line wraps on a narrow phone with large letters', (tester) async {
    await pumpScreen(
      tester,
      size: const Size(320, 640),
      textScale: 1.6,
      page(
        (_, ref) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 38),
          children: [
            for (final trek in ref.watch(liveTreksProvider))
              TrekLine(trek: trek, trailing: const SizedBox(width: 46, height: 46)),
          ],
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump();
    }
  });

  testWidgets('the picker can be typed into and back faster than it fades', (tester) async {
    await pumpScreen(
      tester,
      page((context, _) => TextButton(onPressed: () => pickTrek(context), child: const Text('Go'))),
    );
    await tester.tap(find.text('Go'));
    await letSettle(tester, 1);
    for (final words in ['zzz', '', 'zzz', '']) {
      await tester.enterText(find.byType(TextField), words);
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);
    }
    await letSettle(tester, 1);
    expect(find.text('No trek matches that.'), findsNothing);
    expect(find.byType(TrekLine), findsWidgets);
  });

  group('the review sheet', () {
    Future<void> open(WidgetTester tester, {String as = 'u-ananya'}) async {
      await pumpScreen(
        tester,
        as: as,
        page(
          (context, ref) => TextButton(
            onPressed: () => showReviewSheet(context, ref.read(liveTreksProvider).first),
            child: const Text('Go'),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await letSettle(tester, 1);
    }

    testWidgets('asks for a star, then posts', (tester) async {
      await open(tester);
      SunButton button() => tester.widget<SunButton>(find.widgetWithText(SunButton, 'Post review'));
      expect(button().onPressed, isNull);
      await tester.tap(find.bySemanticsLabel('4 stars'));
      await tester.pump();
      expect(find.text('Very good'), findsOneWidget);
      await tester.tap(find.text('Post review'));
      await letSettle(tester, 1);
      expect(find.text('Thank you. Your review is up.'), findsOneWidget);
    });

    testWidgets('says inside the sheet why it cannot be posted', (tester) async {
      await open(tester, as: 'u-ishaan');
      await tester.tap(find.bySemanticsLabel('4 stars'));
      await tester.pump();
      await tester.tap(find.text('Post review'));
      await tester.pump();
      expect(find.textContaining('explorers can do'), findsOneWidget);
      expect(find.text('Post review'), findsOneWidget);
    });
  });
}
