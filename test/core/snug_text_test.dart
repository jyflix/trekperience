import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/theme/type.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/snug_text.dart';

import '../support/kit.dart';
import '../support/reading.dart';

/// Text that narrows before it is cut off or split.
void main() {
  setUpAll(loadFonts);

  Future<void> write(WidgetTester tester, Widget text, double room, {double scale = 1}) => pumpPart(
    tester,
    textScale: scale,
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: room, child: text),
    ),
  );

  double widthAxis(WidgetTester tester) => tester
      .widget<RichText>(find.byType(RichText))
      .text
      .style!
      .fontVariations!
      .firstWhere((axis) => axis.axis == 'wdth')
      .value;

  testWidgets('stays as it is where there is room', (tester) async {
    await write(tester, SnugText('Kashmir Great Lakes', style: Type.title), 360);
    expect(widthAxis(tester), 106);
  });

  testWidgets('closes up on one line', (tester) async {
    await write(tester, SnugText('Kashmir Great Lakes', style: Type.title), 172);
    expect(widthAxis(tester), lessThan(100));
    expect(tester.getSize(find.byType(SnugText)).height, lessThan(30));
  });

  for (final scale in [1.0, 1.6, 2.0]) {
    testWidgets('never splits a word, at $scale times the size', (tester) async {
      await write(
        tester,
        SnugText('Thiruvananthapuram to Gokarna', lines: null, style: Type.body),
        92,
        scale: scale,
      );
      expect(splitWords(tester), isEmpty);
    });
  }

  testWidgets('closes up rather than being cut off on its last line', (tester) async {
    await write(tester, SnugText('Four steps to go', lines: 2, style: Type.display), 185, scale: 2);
    final text = tester.renderObject<RenderParagraph>(find.byType(RichText));
    expect(text.didExceedMaxLines, isFalse);
    expect(splitWords(tester), isEmpty);
  });

  testWidgets('what is held together does not count as two words', (tester) async {
    await write(
      tester,
      SnugText('3,734\u00a0m above the sea', lines: null, style: Type.title),
      64,
      scale: 2,
    );
    expect(splitWords(tester), isEmpty);
    final text = tester.renderObject<RenderParagraph>(find.byType(RichText));
    final together = text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 7));
    expect(together.last.top, closeTo(together.first.top, 1));
  });

  testWidgets('two buttons side by side are equally tall', (tester) async {
    await pumpPart(
      tester,
      textScale: 2,
      size: const Size(320, 640),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: QuietButton(label: 'Send it back to them', expand: true, onPressed: () {}),
            ),
            Expanded(
              child: SunButton(label: 'Approve', onPressed: () {}),
            ),
          ],
        ),
      ),
    );
    final quiet = tester.getSize(find.byType(QuietButton)).height;
    expect(quiet, greaterThan(90));
    expect(tester.getSize(find.byType(SunButton)).height, quiet);
    expect(splitWords(tester), isEmpty);
  });
}
