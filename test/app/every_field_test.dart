import 'dart:math' as math;

import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/every_page.dart';
import '../support/hand.dart' show pageOnTop;
import '../support/whole_app.dart';

/// Whoever writes sees what they write. Taps every field of every page, lets the
/// keyboard come up, and looks whether the line can still be read: on a common
/// phone, and on the smallest one with the largest letters.
void main() {
  setUpAll(loadFonts);

  for (final role in Role.values) {
    for (final look in [looks.first, looks.last]) {
      testWidgets('${role.label}, ${look.name}', (tester) async {
        final app = await startLooking(tester, look, as: accountOf(role));
        final hidden = <String>[];
        for (final path in [
          ...tabsFor(role),
          ...pagesFor(app.container, role),
          if (role == Role.leader) _someonesHealth(app),
        ]) {
          await app.go(path);
          pageOnTop(tester)?.jumpTo(0);
          await tester.pump(const Duration(milliseconds: 400));
          await for (final field in _fieldsOf(tester)) {
            hidden.addAll([for (final what in await _writeIn(field, tester)) '$path: $what']);
          }
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
        expect(hidden, isEmpty, reason: '\n${hidden.join('\n')}');
      });
    }
  }
}

/// The note at the end of somebody's questions. The page opens on the first one
/// who still has to be asked, and in the evening that is nobody.
String _someonesHealth(WholeApp app) {
  const batch = 'ba-brahmatal-20270108';
  final here = app.container.read(rosterProvider(batch)).firstWhere((one) => one.checkedIn);
  return '${Routes.health(batch)}?person=${here.participant.id}';
}

/// Goes down the page and hands out every field once it can be tapped.
Stream<EditableTextState> _fieldsOf(WidgetTester tester) async* {
  final done = <EditableTextState>{};
  for (var step = 0; step < 16; step++) {
    while (true) {
      final next = [
        for (final field in find.byType(EditableText).hitTestable().evaluate())
          (field as StatefulElement).state as EditableTextState,
      ].where((field) => !done.contains(field)).firstOrNull;
      if (next == null) break;
      done.add(next);
      yield next;
    }
    final page = pageOnTop(tester);
    if (page == null || page.pixels >= page.maxScrollExtent - 1) return;
    page.jumpTo(math.min(page.maxScrollExtent, page.pixels + page.viewportDimension * .5));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Writes a few lines and says what of them could not be seen.
Future<List<String>> _writeIn(EditableTextState field, WidgetTester tester) async {
  final before = field.textEditingValue, screen = tester.view.physicalSize.height / _ratio(tester);
  final keyboard = screen > 700 ? 320.0 : 250.0;
  final problems = <String>[];

  void look(String when) {
    final box = field.renderEditable;
    final line = box.getLocalRectForCaret(field.textEditingValue.selection.extent);
    // Beside the line's beginning: the handle of the cursor hangs there.
    final beside = box.size.width * .7;
    bool isSeen(double y) {
      final at = box.localToGlobal(Offset(beside, y));
      if (at.dy > screen - keyboard) return false;
      final hit = HitTestResult();
      tester.binding.hitTestInView(hit, at, tester.view.viewId);
      return hit.path.any((entry) => entry.target == box);
    }

    var seen = 0;
    for (var y = 1.0; y < box.size.height; y++) {
      if (isSeen(y)) seen++;
    }
    final lines = math.min(box.size.height, line.height * 2).round() - 2;
    if (!isSeen(line.top + 3) || !isSeen(line.bottom - 3) || seen < lines) {
      problems.add('$when only $seen of ${box.size.height.round()} can be seen');
    }
  }

  await tester.tap(find.byWidget(field.widget));
  await tester.pump(const Duration(milliseconds: 60));
  expect(field.widget.focusNode.hasFocus, isTrue);
  await _slide(tester, 0, keyboard);
  look('before a word is written');

  if (field.widget.maxLines != 1) {
    const words =
        'We left at four.\nThe first light was on the ridge.\nThen came clouds.\n'
        'We waited an hour.\nIt opened again.\nWe went on.\nAnd on.';
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    look('after seven lines');
  }
  field.widget.controller.value = before;
  field.widget.focusNode.unfocus();
  await _slide(tester, keyboard, 0);
  return problems;
}

double _ratio(WidgetTester tester) => tester.view.devicePixelRatio;

/// Keyboards do not appear, they come up.
Future<void> _slide(WidgetTester tester, double from, double to) async {
  for (var i = 1; i <= 5; i++) {
    tester.view.viewInsets = FakeViewPadding(bottom: (from + (to - from) * i / 5) * _ratio(tester));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}
