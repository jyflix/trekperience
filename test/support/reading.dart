import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/pressable.dart';

/// Words on screen that go on in the next line, such as "Kedarkant / ha".
///
/// Nothing overflows when that happens and nothing is missing, so no other
/// check would notice.
Set<String> splitWords(WidgetTester tester) {
  final screen = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final split = <String>{};
  // The finder leaves out the tabs and pages behind this one.
  for (final part in find.byType(RichText).evaluate()) {
    final text = part.renderObject! as RenderParagraph;
    if (!text.hasSize || text.size.isEmpty || text.debugNeedsLayout) continue;
    if (!MatrixUtils.transformRect(
      text.getTransformTo(null),
      Offset.zero & text.size,
    ).overlaps(screen)) {
      continue;
    }
    final words = text.text.toPlainText(includeSemanticsLabels: false);
    for (final word in _word.allMatches(words)) {
      final boxes = text.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      if (boxes.isEmpty) continue;
      final first = boxes.first, last = boxes.last;
      if (last.top > first.top + (first.bottom - first.top) * .6) split.add(word[0]!);
    }
  }
  return split;
}

/// Words that stand twice in a row, as in "20 km km". Somebody who sells tents
/// at the campfire may shout "CHEAP CHEAP".
Set<String> saidTwice() => {
  for (final part in find.byType(RichText).evaluate())
    for (final twice in _twice.allMatches((part.widget as RichText).text.toPlainText())) twice[0]!,
};

final _twice = RegExp(
  r'(?<![\p{L}\p{M}\p{N}])(\p{L}*\p{Ll}\p{L}*)\s+\1(?![\p{L}\p{M}\p{N}])',
  unicode: true,
);

/// [words] as the app writes them: a hard space keeps every unit on the line of
/// its number.
String asWritten(String words) =>
    words.replaceAllMapped(RegExp(r'(\d) (m|km|ft)\b'), (found) => '${found[1]}\u00a0${found[2]}');

/// A run of letters and digits. At anything else a line may break.
final _word = RegExp(r'[\p{L}\p{M}\p{N}]{2,}', unicode: true);

/// What can be turned up and down but does not say what it is.
Set<String> namelessSliders(WidgetTester tester) {
  final nameless = <String>{};
  void visit(SemanticsNode node) {
    final said = node.getSemanticsData();
    if (said.hasAction(SemanticsAction.increase) || said.hasAction(SemanticsAction.decrease)) {
      if (said.label.trim().isEmpty) nameless.add('"${said.value}"');
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  final root = tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root != null) visit(root);
  return nameless;
}

/// What can be tapped and is too small to hit, although no screen reader knows
/// of it. The guidelines of flutter_test only measure what is read out.
Set<String> smallAndSilent(WidgetTester tester) {
  final small = <String>{};
  for (final button in find.byType(Pressable).evaluate()) {
    final box = button.renderObject! as RenderBox;
    if ((button.widget as Pressable).onTap == null || !box.hasSize) continue;
    if (box.size.shortestSide >= 44) continue;
    var isSilent = false;
    button.visitAncestorElements((above) {
      isSilent = switch (above.widget) {
        ExcludeSemantics(:final excluding) => excluding,
        Semantics(:final excludeSemantics) => excludeSemantics,
        _ => false,
      };
      return !isSilent && above.widget is! Scaffold;
    });
    if (isSilent) small.add('${box.size.width.round()} x ${box.size.height.round()}');
  }
  return small;
}
