import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/theme/palette.dart';
import 'package:trekperience/core/theme/space.dart';
import 'package:trekperience/core/theme/type.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/elevation_profile.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/ui/pick_day.dart';

import '../support/kit.dart';
import '../support/reading.dart';

/// The app read aloud, in large letters, on a tablet, and outdoors.
void main() {
  setUpAll(loadFonts);

  double contrast(Color a, Color b) {
    final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  /// Everything that is read out, in the order in which it is read.
  List<String> said(WidgetTester tester) => [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (node.label.isNotEmpty) node.label,
  ];

  group('read aloud', () {
    testWidgets('a question comes right before its answers', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPart(
        tester,
        TrailPage(
          title: 'About you',
          children: [
            Column(
              children: [
                const Text('Blood group'),
                QuietButton(label: 'O+', onPressed: () {}),
                const Text('Who should we call?'),
                QuietButton(label: 'Mother', onPressed: () {}),
              ],
            ),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final order = said(tester);
      int at(String text) => order.indexWhere((label) => label == text);
      expect(at('Blood group'), inExclusiveRange(-1, at('O+')));
      expect(at('O+'), lessThan(at('Who should we call?')));
      expect(at('Who should we call?'), lessThan(at('Mother')));
      semantics.dispose();
    });

    testWidgets('a round button is one button', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPart(
        tester,
        Center(
          child: RoundAction(icon: Icons.close_rounded, label: 'Close', onPressed: () {}),
        ),
      );
      final node = tester.semantics.find(find.byType(RoundAction));
      expect(node, isSemantics(label: 'Close', isButton: true, hasTapAction: true));
      expect(node.childrenCount, 0);
      semantics.dispose();
    });

    testWidgets('a button at the end of a field is found next to the field', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPart(
        tester,
        Column(
          children: [
            Entry(
              label: 'Your own things',
              button: RoundAction(icon: Icons.add_rounded, label: 'Add', onPressed: () {}),
            ),
          ],
        ),
      );
      expect(find.bySemanticsLabel('Add'), findsOneWidget);
      final field = tester.getRect(find.byType(TextFormField));
      final button = tester.getRect(find.byType(RoundAction));
      expect(field.right - button.right, 5);
      expect(button.center.dy, closeTo(field.center.dy, .6));
      semantics.dispose();
    });

    testWidgets('a choice says which one is taken', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPart(
        tester,
        Column(
          children: [
            TrailRow(title: 'Highest first', selected: true, onTap: () {}),
            TrailRow(title: 'Cheapest first', selected: false, onTap: () {}),
            TrailRow(title: 'Something else', onTap: () {}),
          ],
        ),
      );
      SemanticsNode row(String title) => tester.semantics.find(
        find.ancestor(of: find.text(title), matching: find.byType(TrailRow)),
      );
      expect(row('Highest first'), isSemantics(isSelected: true));
      expect(row('Cheapest first'), isSemantics(isSelected: false, hasSelectedState: true));
      expect(row('Something else'), isSemantics(hasSelectedState: false));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      // An arrow would promise another page.
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the heights of a walk can be gone through stop by stop', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPart(
        tester,
        const ElevationProfile(
          points: [
            (km: 0, altitudeM: 2330, name: 'Lohajung'),
            (km: 3, altitudeM: 2700, name: null),
            (km: 6, altitudeM: 3030, name: 'Bekaltal'),
            (km: 12, altitudeM: 3850, name: 'Brahmatal top'),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      final profile = find.semantics.byLabel(RegExp('^Elevation profile'));
      expect(
        profile.evaluate().single,
        isSemantics(
          value: asWritten('Lohajung, 2,330 m, 0 km'),
          increasedValue: asWritten('Bekaltal, 3,030 m, 6 km'),
        ),
      );
      tester.semantics.increase(profile);
      await tester.pump();
      tester.semantics.increase(profile);
      await tester.pump();
      expect(
        profile.evaluate().single,
        isSemantics(value: asWritten('Brahmatal top, 3,850 m, 12 km'), hasIncreaseAction: false),
      );
      tester.semantics.decrease(profile);
      await tester.pump();
      expect(profile.evaluate().single, isSemantics(value: asWritten('Bekaltal, 3,030 m, 6 km')));
      semantics.dispose();
    });
  });

  testWidgets('bold text is bold letters, and nothing else changes', (tester) async {
    Future<(FontWeight?, double)> body({required bool bold}) async {
      await pumpPart(
        tester,
        MediaQuery(
          data: MediaQueryData(boldText: bold),
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('Two small lakes', style: Type.body),
          ),
        ),
      );
      final text = tester.widget<RichText>(find.byType(RichText)).text.style!;
      expect(text.fontVariations, Type.body.fontVariations);
      return (text.fontWeight, tester.getSize(find.byType(Text)).width);
    }

    final (light, narrow) = await body(bold: false);
    final (heavy, wide) = await body(bold: true);
    expect(light, const FontWeight(420));
    expect(heavy, FontWeight.bold);
    // Drawn with its bold letters, which are wider, and not just smeared.
    expect(wide, greaterThan(narrow * 1.02));
  });

  group('the calendar', () {
    Future<List<DateTime?>> open(WidgetTester tester, {double textScale = 1}) async {
      final picked = <DateTime?>[];
      await pumpPart(
        tester,
        textScale: textScale,
        Builder(
          builder: (context) => SunButton(
            label: 'Pick',
            onPressed: () async => picked.add(
              await pickDay(
                context,
                question: 'When are you leaving?',
                from: DateTime(2027, 1, 9),
                until: DateTime(2028),
                today: DateTime(2027, 1, 9),
                picked: DateTime(2027, 1, 16),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pick'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      return picked;
    }

    testWidgets('starts on a Monday and writes the day before the month', (tester) async {
      final picked = await open(tester);
      expect(find.text('Sat, 16 Jan'), findsOneWidget);
      expect(find.text('January 2027'), findsOneWidget);
      // The first column is Monday, and the 18th of January 2027 is one.
      final columns = [
        for (final day in ['18', '19', '20', '21', '22', '23', '24'])
          tester.getCenter(find.text(day)).dx,
      ];
      expect(columns, [...columns]..sort());
      await tester.tap(find.text('18'));
      await tester.tap(find.text('OK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(picked, [DateTime(2027, 1, 18)]);
    });

    testWidgets('shows its whole date in large letters on a small phone', (tester) async {
      await open(tester, textScale: 1.6);
      final date = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text('Sat, 16 Jan'), matching: find.byType(RichText)),
      );
      expect(date.didExceedMaxLines, isFalse);
      expect(splitWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    test('reads a date as it is typed here', () {
      const dates = IndianDates();
      expect(dates.parseCompactDate('16/01/2027'), DateTime(2027, 1, 16));
      expect(
        dates.parseCompactDate(dates.formatCompactDate(DateTime(2027, 12, 3))),
        DateTime(2027, 12, 3),
      );
      for (final wrong in ['31/06/2027', '01/16/2027', '16.1.27', '', null]) {
        expect(dates.parseCompactDate(wrong), isNull, reason: '$wrong');
      }
    });
  });

  group('a tab without a picture', () {
    Future<void> open(WidgetTester tester) async {
      await pumpPart(
        tester,
        MediaQuery(
          data: const MediaQueryData(size: Size(320, 640), padding: EdgeInsets.only(top: 40)),
          child: TabPage(
            title: 'Batches',
            children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('Row $i'))],
          ),
        ),
      );
    }

    testWidgets('keeps its name, and the clock free, once it has been scrolled', (tester) async {
      await open(tester);
      expect(find.text('Batches'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      final bar = find.ancestor(of: find.text('Batches').last, matching: find.byType(Container));
      expect(tester.getRect(bar.first), const Rect.fromLTWH(0, 40, 320, 46));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(find.text('Batches'), findsOneWidget);
    });

    testWidgets('puts below its name whatever is scrolled into view', (tester) async {
      await open(tester);
      Scrollable.ensureVisible(tester.element(find.text('Row 6')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Row 6')).dy, 40 + 46);
    });
  });

  group('on a tablet', () {
    const tablet = Size(1194, 834);

    testWidgets('lines and buttons stay as wide as the eye can follow', (tester) async {
      await pumpPart(
        tester,
        size: tablet,
        TrailPage(
          title: 'Helplines',
          bottom: SunButton(label: 'Call 112', onPressed: () {}),
          children: const [TrailRow(title: 'State control room', detail: '1070')],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      for (final part in [find.byType(TrailRow), find.byType(SunButton)]) {
        final box = tester.getRect(part);
        expect(box.width, Space.widest);
        expect(box.center.dx, tablet.width / 2);
      }
    });

    testWidgets('a sheet measures its contents by itself', (tester) async {
      await pumpPart(
        tester,
        size: tablet,
        Builder(
          builder: (context) => SunButton(
            label: 'Open',
            onPressed: () => showTrailSheet<void>(
              context,
              title: 'What is here?',
              builder: (sheet) => Padding(
                padding: Space.pageOf(sheet),
                child: Text('${MediaQuery.sizeOf(sheet).width}'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('${Space.widest}'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    final c = dark ? Palette.dark : Palette.day;
    group(dark ? 'in the dark' : 'by day', () {
      testWidgets('a button that waits can still be read', (tester) async {
        await pumpPart(
          tester,
          dark: dark,
          const Column(
            children: [
              SunButton(label: 'Pick a date', onPressed: null),
              QuietButton(label: 'Choose what it is', onPressed: null),
            ],
          ),
        );
        for (final label in ['Pick a date', 'Choose what it is']) {
          final ink = tester.renderObject<RenderParagraph>(find.text(label)).text.style!.color!;
          expect(contrast(ink, c.sunken), greaterThan(4.5), reason: label);
        }
      });

      testWidgets('the chosen half of a switch is the lighter one', (tester) async {
        await pumpPart(
          tester,
          dark: dark,
          Segments(options: const {'list': 'List', 'map': 'Map'}, value: 'list', onChanged: (_) {}),
        );
        final plates = [
          for (final box in tester.widgetList<DecoratedBox>(
            find.descendant(
              of: find.byWidgetPredicate((widget) => widget is Segments),
              matching: find.byType(DecoratedBox),
            ),
          ))
            if (box.decoration case BoxDecoration(:final color?)) color,
        ];
        expect(plates.length, greaterThanOrEqualTo(2));
        final track = plates.first, thumb = plates[1];
        expect(thumb.computeLuminance(), greaterThan(track.computeLuminance()));
        expect(contrast(c.ink, thumb), greaterThan(7));
        expect(contrast(c.inkSoft, track), greaterThan(4.5));
      });
    });
  }
}
