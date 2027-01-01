import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/scenery/light.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/core/theme/palette.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/ui/mobile_entry.dart';
import 'package:trekperience/core/ui/picks.dart';
import 'package:trekperience/core/ui/scene_header.dart';

import '../support/kit.dart';

void main() {
  setUpAll(loadFonts);

  group('segments', () {
    Future<List<String>> pumpSegments(WidgetTester tester, {required double scale}) async {
      final picked = <String>[];
      var value = 'high';
      await pumpPart(
        tester,
        textScale: scale,
        still: true,
        StatefulBuilder(
          builder: (_, set) => Segments(
            options: const {'base': 'Trailhead', 'high': 'Highest point'},
            value: value,
            onChanged: (next) => set(() => picked.add(value = next)),
          ),
        ),
      );
      return picked;
    }

    testWidgets('stand in one track while their words fit', (tester) async {
      final picked = await pumpSegments(tester, scale: 1);
      expect(find.byType(PickChip), findsNothing);
      await tester.tap(find.text('Trailhead'));
      await tester.pump();
      await tester.tap(find.text('Trailhead'));
      expect(picked, ['base']);
    });

    testWidgets('become chips where they do not', (tester) async {
      final picked = await pumpSegments(tester, scale: 2.2);
      expect(find.byType(PickChip), findsNWidgets(2));
      await tester.tap(find.text('Trailhead'));
      await tester.pump();
      await tester.tap(find.text('Trailhead'));
      expect(picked, ['base']);
      expect(_lines(tester, 'Highest point'), 1);
    });
  });

  group('long words never break in two', () {
    for (final title in ['Notifications', 'Harishchandragad', 'Meesapulimala climb']) {
      testWidgets('in a page called $title', (tester) async {
        await pumpPart(tester, textScale: 1.6, TrailPage(title: title, children: const []));
        // The first is the one in the bar.
        expect(_lines(tester, title), title.split(' ').length);
      });
    }

    testWidgets('over a scene', (tester) async {
      await pumpPart(
        tester,
        textScale: 1.6,
        const CustomScrollView(
          slivers: [
            SceneHeader(scene: EmptyState.quiet, title: 'Harishchandragad', hour: 12),
            SliverToBoxAdapter(child: SizedBox(height: 900)),
          ],
        ),
      );
      expect(_lines(tester, 'Harishchandragad'), 1);
    });

    testWidgets('in a row between an icon and a button', (tester) async {
      await pumpPart(
        tester,
        textScale: 1.6,
        const TrailRow(
          title: 'Harishchandragad',
          icon: Icons.hiking_rounded,
          trailing: SizedBox(width: 90, height: 40),
        ),
      );
      expect(_lines(tester, 'Harishchandragad'), 1);
    });
  });

  group('the status bar', () {
    final skies = [
      for (final air in Air.values)
        for (var hour = 0.0; hour < 24; hour++) (air: air, hour: hour),
    ];

    Future<Brightness?> iconsOver(WidgetTester tester, {required bool white}) async {
      final sky = skies.firstWhere((sky) => Light.at(sky.hour, sky.air).wantsWhiteText == white);
      await pumpPart(
        tester,
        // A theme that would ask for the other ones.
        dark: !white,
        Builder(
          builder: (context) => AnnotatedRegion(
            value: TrailTheme.bars(context.palette),
            child: CustomScrollView(
              slivers: [
                SceneHeader(
                  scene: EmptyState.quiet.copyWith(air: sky.air),
                  title: 'A walk',
                  hour: sky.hour,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      return SystemChrome.latestStyle?.statusBarIconBrightness;
    }

    testWidgets('is white over a deep sky', (tester) async {
      expect(await iconsOver(tester, white: true), Brightness.light);
    });

    testWidgets('is dark over a pale one', (tester) async {
      expect(await iconsOver(tester, white: false), Brightness.dark);
    });
  });

  group('the action of a section', () {
    Future<void> pumpTitle(WidgetTester tester, double scale) => pumpPart(
      tester,
      textScale: scale,
      SectionTitle('Learn before you go', action: 'All lessons', onAction: () {}),
    );

    testWidgets('stands beside the title', (tester) async {
      await pumpTitle(tester, 1);
      final title = tester.getRect(find.text('Learn before you go'));
      final action = tester.getRect(find.text('All lessons'));
      expect(action.left, greaterThan(title.left + 100));
      expect(action.bottom, closeTo(title.bottom, 6));
      expect(action.right, 320);
    });

    testWidgets('drops below it when both do not fit', (tester) async {
      await pumpTitle(tester, 1.6);
      final title = tester.getRect(find.text('Learn before you go'));
      final action = tester.getRect(find.text('All lessons'));
      expect(action.top, greaterThan(title.bottom));
      expect(action.left, title.left);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });
  });

  group('a mobile number', () {
    test('is read however it is typed', () {
      expect(mobileDigits('+91 98765 43210'), '9876543210');
      expect(mobileDigits('098765-43210'), '9876543210');
      expect(groupMobile('9876543210'), '98765 43210');
      expect(mobileProblem('9876543210'), isNull);
      expect(mobileProblem('5'), contains('start with 6, 7, 8 or 9'));
      expect(mobileProblem('98765', typing: true), isNull);
      expect(mobileProblem('98765'), contains('5 digits'));
      expect(mobileProblem(''), isNotNull);
    });

    testWidgets('keeps the caret where somebody corrects it', (tester) async {
      final number = TextEditingController();
      addTearDown(number.dispose);
      await pumpPart(tester, MobileEntry(label: 'Mobile number', controller: number));
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '9876543', selection: TextSelection.collapsed(offset: 7)),
      );
      expect(number.text, '98765 43');
      expect(number.selection.baseOffset, 8);
      // A digit put in after the second.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '981765 43', selection: TextSelection.collapsed(offset: 3)),
      );
      expect(number.text, '98176 543');
      expect(number.selection.baseOffset, 3);
      // A pasted one leaves it at the end.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '+91 98765 43210',
          selection: TextSelection.collapsed(offset: 15),
        ),
      );
      expect(number.text, '98765 43210');
      expect(number.selection.baseOffset, 11);
    });
  });

  testWidgets('a question with chips says what is wrong with the answer', (tester) async {
    final picked = <String?>[];
    await pumpPart(
      tester,
      Picks<String?>(
        label: 'Blood group',
        options: const {'O+': 'O+', null: 'Not sure'},
        isPicked: (group) => group == 'O+',
        error: 'Choose one.',
        onPick: picked.add,
      ),
    );
    expect(tester.widget<PickChip>(find.widgetWithText(PickChip, 'O+')).picked, isTrue);
    await tester.tap(find.text('Not sure'));
    expect(picked, [null]);
    expect(find.text('Choose one.'), findsOneWidget);
  });
}

/// How many lines the last text that says [words] takes up.
int _lines(WidgetTester tester, String words) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: find.text(words), matching: find.byType(RichText)).last,
    )
    .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: words.length))
    .map((box) => box.top.round())
    .toSet()
    .length;
