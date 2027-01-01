import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/ascend.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/fade.dart';
import 'package:trekperience/core/motion/glide.dart';
import 'package:trekperience/core/motion/grow.dart';
import 'package:trekperience/core/motion/motion.dart';

import '../support/kit.dart';

void main() {
  setUpAll(loadFonts);

  group('fading', () {
    test('only what is on its way in or out gets a layer', () {
      List<Symbol> calls(double alpha) {
        final canvas = TestRecordingCanvas();
        canvas.faded(alpha, null, () => canvas.drawCircle(Offset.zero, 5, Paint()));
        return [for (final call in canvas.invocations) call.invocation.memberName];
      }

      expect(calls(0), isEmpty);
      expect(calls(.4), [#saveLayer, #drawCircle, #restore]);
      expect(calls(1), [#save, #drawCircle, #restore]);
    });

    testWidgets('there and back before the first has gone', (tester) async {
      final shown = ValueNotifier('a');
      addTearDown(shown.dispose);
      await pumpPart(
        tester,
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, value, _) => AnimatedSwitcher(
            duration: Motion.base,
            transitionBuilder: plainFade,
            child: Text(value, key: ValueKey(value)),
          ),
        ),
      );
      for (final next in ['b', 'a', 'b', 'a']) {
        shown.value = next;
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(find.text('a'), findsOneWidget);
      expect(find.text('b'), findsNothing);
    });

    test('every AnimatedSwitcher says how it fades', () {
      // The default is keyed by its child and breaks on the way back.
      expect(_calls('AnimatedSwitcher(', without: 'transitionBuilder:'), isEmpty);
    });
  });

  group('growing', () {
    Future<ValueNotifier<double>> pumpGrow(WidgetTester tester, {required bool still}) async {
      final tall = ValueNotifier(40.0);
      addTearDown(tall.dispose);
      await pumpPart(
        tester,
        still: still,
        Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: tall,
            builder: (_, tall, _) => Grow(child: SizedBox(width: 80, height: tall)),
          ),
        ),
      );
      return tall;
    }

    testWidgets('takes its time', (tester) async {
      final tall = await pumpGrow(tester, still: false);
      tall.value = 200;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.getSize(find.byType(Grow)).height, inExclusiveRange(40, 200));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Grow)).height, 200);
    });

    testWidgets('is there at once with reduced motion', (tester) async {
      final tall = await pumpGrow(tester, still: true);
      tall.value = 200;
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(Grow)).height, 200);
    });

    test('nobody uses an AnimatedSize of their own', () {
      expect(_calls('AnimatedSize(', except: 'lib/core/motion/grow.dart'), isEmpty);
    });
  });

  testWidgets('a chart draws itself after one long jump', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpPart(
      tester,
      SingleChildScrollView(
        controller: scroll,
        child: Column(
          children: [
            const SizedBox(height: 3000),
            Reveal(builder: (_, t) => Text('drawn ${(t * 100).round()}')),
            const SizedBox(height: 300),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.text('drawn 0'), findsOneWidget);

    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('drawn 100'), findsOneWidget);
  });

  group('sliding to confirm', () {
    Rect thumb(WidgetTester tester) => tester.getRect(
      find.ancestor(of: find.byType(Icon), matching: find.byType(Container)).first,
    );

    for (final (label, scale, width) in [
      ('Slide to promise', 1.0, 280.0),
      ('Slide to promise', 1.6, 280.0),
      ('Slide to change role', 1.6, 280.0),
      ('Slide to change role', 2.0, 240.0),
    ]) {
      testWidgets('"$label" at $scale in $width lies beside the thumb', (tester) async {
        await pumpPart(
          tester,
          still: true,
          textScale: scale,
          Center(
            child: SizedBox(
              width: width,
              child: SlideToConfirm(label: label, onConfirmed: () async => true),
            ),
          ),
        );
        final track = tester.getRect(find.byType(SlideToConfirm));
        final words = tester.getRect(find.text(label));
        expect(words.left, greaterThanOrEqualTo(thumb(tester).right));
        expect(words.right, lessThanOrEqualTo(track.right));
        expect(words.top, greaterThanOrEqualTo(track.top + 8));
        expect(words.bottom, lessThanOrEqualTo(track.bottom - 8));
        expect(track.height, greaterThanOrEqualTo(64));
      });
    }

    testWidgets('confirms at the end of the way, whatever the size of the letters', (tester) async {
      var confirmed = 0;
      await pumpPart(
        tester,
        still: true,
        textScale: 1.6,
        Center(
          child: SizedBox(
            width: 280,
            child: SlideToConfirm(
              label: 'Slide to call it off',
              doneLabel: 'Called off for good',
              onConfirmed: () async {
                confirmed++;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.drag(find.byType(SlideToConfirm), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(confirmed, 1);
      expect(
        tester.getRect(find.text('Called off for good')).right,
        lessThanOrEqualTo(thumb(tester).left),
      );
    });
  });

  group('a page that scrolls by itself', () {
    late ScrollController scroll;
    late GlobalKey row;
    var pressed = 0;

    Future<void> page(WidgetTester tester, {bool still = false}) {
      scroll = ScrollController();
      addTearDown(scroll.dispose);
      row = GlobalKey();
      pressed = 0;
      return pumpPart(
        tester,
        still: still,
        CustomScrollView(
          controller: scroll,
          slivers: [
            SliverAppBar(pinned: true, leading: BackButton(onPressed: () => pressed++)),
            SliverList.builder(
              itemCount: 60,
              itemBuilder: (_, i) => SizedBox(key: i == 40 ? row : null, height: 50),
            ),
          ],
        ),
      );
    }

    testWidgets('stops for a finger, which still does what it came for', (tester) async {
      await page(tester);
      scroll.glideTo(1200, duration: Motion.grand);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final there = scroll.offset;
      expect(there, inExclusiveRange(0, 1200));
      await tester.tap(find.byType(BackButton));
      await tester.pump(Motion.grand);
      expect(pressed, 1);
      expect(scroll.offset, closeTo(there, 1));
    });

    testWidgets('arrives, and not past the end', (tester) async {
      await page(tester);
      scroll.glideTo(99999);
      await tester.pumpAndSettle();
      expect(scroll.offset, scroll.position.maxScrollExtent);
      scroll.glideTo(0).ignore();
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
    });

    testWidgets('is there at once with less motion', (tester) async {
      await page(tester, still: true);
      scroll.glideTo(1200).ignore();
      await tester.pump();
      expect(scroll.offset, 1200);
    });

    testWidgets('brings a row into view, where it was asked to', (tester) async {
      await page(tester);
      scroll.jumpTo(1700);
      await tester.pump();
      glideIntoView(row.currentContext!, alignment: .5).ignore();
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byKey(row)).dy,
        // Half-way down what the pinned bar leaves free.
        closeTo(tester.getCenter(find.byType(CustomScrollView)).dy + kToolbarHeight / 2, 1),
      );
      // Already in view: nothing moves.
      final there = scroll.offset;
      glideIntoView(
        row.currentContext!,
        policy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ).ignore();
      await tester.pumpAndSettle();
      expect(scroll.offset, there);
    });

    test('never with the calls that make it deaf', () {
      // Without a duration it is there at once, and nobody waits.
      final atOnce = _calls('.ensureVisible(', without: 'duration').toSet();
      expect(_calls('.ensureVisible(').toSet().difference(atOnce), isEmpty);
      expect(_calls('croll.animateTo('), isEmpty);
    });
  });
}

/// Where the app calls [what] and does not say [without] between its brackets.
List<String> _calls(String what, {String? without, String? except}) => [
  for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
    if (file.path.endsWith('.dart') && file.path != except)
      for (final match in what.allMatches(file.readAsStringSync()))
        if (_brackets(match.input, match.end) case final inside
            when without == null || !inside.contains(without))
          '${file.path}:${'\n'.allMatches(match.input.substring(0, match.start)).length + 1}',
];

String _brackets(String code, int from) {
  var depth = 1, at = from;
  while (depth > 0 && at < code.length) {
    depth += switch (code[at]) {
      '(' => 1,
      ')' => -1,
      _ => 0,
    };
    at++;
  }
  return code.substring(from, at);
}
