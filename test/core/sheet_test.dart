import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/layout.dart';

import '../support/kit.dart';

/// A sheet on which something is decided with a slide, and which then closes by
/// itself.
void main() {
  setUpAll(loadFonts);

  const refund = '₹500 back';
  late List<String?> answers;
  late NavigatorState pages;

  Future<void> wait(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> start(WidgetTester tester) => pumpPart(
    tester,
    Builder(
      builder: (context) {
        pages = Navigator.of(context);
        return Center(
          child: SunButton(
            label: 'Open',
            onPressed: () async => answers.add(
              await showTrailSheet<String>(
                context,
                title: 'Cancel the trip?',
                builder: (sheet) => Column(
                  children: [
                    SlideToConfirm(
                      label: 'Slide to cancel',
                      doneLabel: 'Cancelled',
                      onConfirmed: () async {
                        closeSheetSoon(sheet, refund);
                        return true;
                      },
                    ),
                    QuietButton(
                      label: 'Keep the trip',
                      onPressed: () => Navigator.of(sheet).pop('kept'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Future<void> slide(WidgetTester tester) async {
    answers = [];
    await tester.tap(find.text('Open'));
    await wait(tester, 600);
    await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
    await tester.pump();
  }

  void expectThePage(List<String?> answer) {
    expect(answers, answer);
    expect(find.byType(SlideToConfirm), findsNothing);
    expect(find.text('Open').hitTestable(), findsOneWidget);
  }

  testWidgets('leaves time to read what it did', (tester) async {
    await start(tester);
    await slide(tester);
    await wait(tester, 700);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(answers, isEmpty);
    await wait(tester, 800);
    expectThePage([refund]);
  });

  testWidgets('closed by hand at the same time, it leaves the page alone', (tester) async {
    await start(tester);
    for (var after = 0; after <= 1200; after += 40) {
      await slide(tester);
      await wait(tester, after);
      await tester.tapAt(const Offset(195, 60));
      await wait(tester, 1400);
      expectThePage([refund]);
    }
  });

  testWidgets('no longer takes back what is done', (tester) async {
    await start(tester);
    await slide(tester);
    await wait(tester, 300);
    await tester.tap(find.text('Keep the trip'), warnIfMissed: false);
    await wait(tester, 1400);
    expectThePage([refund]);
  });

  testWidgets('goes from under a page that came up over it', (tester) async {
    await start(tester);
    await slide(tester);
    await wait(tester, 300);
    pages.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('SOS')))).ignore();
    await wait(tester, 2000);
    expect(find.text('SOS').hitTestable(), findsOneWidget);
    expect(answers, [refund]);
    pages.pop();
    await wait(tester, 800);
    expectThePage([refund]);
  });

  testWidgets('tells a screen reader that it is done', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    answers = [];
    await tester.tap(find.text('Open'));
    await wait(tester, 600);
    tester.semantics.tap(find.semantics.byLabel('Double tap to cancel'));
    await wait(tester, 500);
    expect(find.semantics.byLabel('Double tap to cancel'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cancelled')),
      isSemantics(label: 'Cancelled', isLiveRegion: true, isButton: false),
    );
    await wait(tester, 1000);
    expectThePage([refund]);
    semantics.dispose();
  });
}
