import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/live/position_source.dart';

import 'whole_app.dart';

/// Somebody with the phone in their hand. They know nothing of keys, routes or
/// the store: they read what is on screen, scroll when they do not see what
/// they are looking for, tap it and type.
class Hand {
  Hand._(this.app);

  final WholeApp app;
  late final SemanticsHandle _semantics;

  /// Opens the app and waits until the mark is painted and the first page there.
  static Future<Hand> open(
    WidgetTester tester, {
    String? as,
    DateTime Function()? clock,
    PositionSource gps = const NoGps(),
    List<Override> overrides = const [],
  }) async {
    final hand = Hand._(
      await WholeApp.start(tester, as: as, clock: clock, gps: gps, overrides: overrides),
    );
    hand._semantics = tester.ensureSemantics();
    await letSettle(tester, 4);
    return hand;
  }

  /// The last thing in a story: takes the app down, and waits for the timers of
  /// its last page.
  Future<void> putDown() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    _semantics.dispose();
  }

  T read<T>(ProviderListenable<T> provider) => app.container.read(provider);

  WidgetTester get tester => app.tester;

  /// Scrolls to [what] and taps the middle of it. [what] is a whole text or a
  /// whole label, or else a part of one.
  ///
  /// When it is there more than once, [under] says which is meant: the first
  /// one under that.
  Future<void> tap(Pattern what, {Pattern? under}) async {
    if (under == null) {
      await tester.tap((await _lookFor(what)).first);
      return letSettle(tester);
    }
    final above = tester.getCenter((await _lookFor(under)).first).dy;
    // Brings it up the page, so that what belongs to it has come into view.
    final page = pageOnTop(tester);
    final by = page == null
        ? 0.0
        : math.min(page.maxScrollExtent - page.pixels, above - tester.view.padding.top / 2 - 80);
    if (by > 0) {
      page!.jumpTo(page.pixels + by);
      await letSettle(tester, 1);
    }
    final line = above - math.max(0, by);
    for (final element in _matches(what).evaluate()) {
      final one = find.byElementPredicate((other) => other == element);
      if (tester.getCenter(one).dy <= line) continue;
      await tester.tap(one);
      return letSettle(tester);
    }
    fail('There is no "${_say(what)}" under "${_say(under)}". ${_page()}');
  }

  /// Types [text] into the field labelled [label], in place of what is there.
  Future<void> type(Pattern label, String text) async {
    await _lookFor(label, among: _fields);
    await tester.enterText(_fields(label).first, text);
    await letSettle(tester, 1);
  }

  /// Drags the thumb of a slide to the top of its ridge.
  Future<void> slide() async {
    final track = find.byType(SlideToConfirm).hitTestable();
    expect(track, findsOneWidget, reason: 'Nothing to slide. ${_page()}');
    final box = tester.getRect(track);
    final thumb = await tester.startGesture(box.centerLeft + const Offset(30, 0));
    for (var i = 0; i < 12; i++) {
      await thumb.moveBy(Offset(box.width / 11, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await thumb.up();
    await letSettle(tester, 3);
  }

  /// Presses [what] and keeps the finger there.
  Future<void> hold(Pattern what, Duration time) async {
    final found = await _lookFor(what);
    final finger = await tester.startGesture(tester.getCenter(found.first));
    for (var t = Duration.zero; t < time; t += const Duration(milliseconds: 100)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await finger.up();
    await letSettle(tester);
  }

  /// The back button of the page on top.
  Future<void> back() => tap(RegExp(r'^(Back|Close|Go back)$'));

  /// The back gesture of the phone. False when the app let it through, which
  /// closes the app.
  Future<bool> systemBack() async {
    final taken = await tester.binding.handlePopRoute();
    await letSettle(tester);
    return taken;
  }

  /// Hands the phone to one of the demo accounts, through the sheet that is
  /// there for it.
  Future<void> become(String firstName) async {
    await openAccounts();
    await tap(RegExp('^$firstName .*, '));
  }

  /// Puts the phone away and takes it out again, which is when the app looks at
  /// the calendar.
  Future<void> wakePhone() async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await letSettle(tester);
  }

  /// Opens the sheet with the accounts, from any tab.
  Future<void> openAccounts() async {
    await tester.longPress(_matches(RegExp(r'^You(,|$)')).last);
    await letSettle(tester);
  }

  /// Scrolls until [what] can be seen, and fails with what is there instead.
  Future<void> sees(Pattern what) => _lookFor(what);

  /// Goes through the whole page on top, and fails when [what] is there.
  Future<void> doesNotSee(Pattern what) async {
    if (await _search(what, _matches) != null) {
      fail('"${_say(what)}" is there, on ${app.at}. ${_page()}');
    }
  }

  Future<Finder> _lookFor(Pattern what, {Finder Function(Pattern)? among}) async {
    var found = await _search(what, among ?? _matches);
    if (found == null) {
      // Something may still be on its way in. Nobody gives up at once.
      await letSettle(tester, 4);
      found = await _search(what, among ?? _matches);
    }
    if (found == null) fail('Cannot find "${_say(what)}" on ${app.at}. ${_page()}');
    return found;
  }

  Future<Finder?> _search(Pattern what, Finder Function(Pattern) among) async {
    Finder? here() {
      final found = among(what);
      return found.evaluate().isEmpty ? null : found;
    }

    if (here() case final found?) return found;
    final page = pageOnTop(tester);
    if (page == null) return null;
    // On from here first, then from the top.
    for (final from in {page.pixels, 0.0}) {
      if (!page.hasContentDimensions) break;
      page.jumpTo(from);
      await letSettle(tester, 1);
      for (var step = 0; step < 60; step++) {
        if (here() case final found?) return found;
        if (!page.hasContentDimensions || page.pixels >= page.maxScrollExtent) break;
        page.jumpTo(math.min(page.maxScrollExtent, page.pixels + page.viewportDimension * .35));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 400));
      }
    }
    return null;
  }

  /// The best reading of [what]: the whole of a text, the whole of a label, a
  /// part of a label, a part of a text. Only what a finger would hit.
  Finder _matches(Pattern what) {
    final tries = [
      if (what is String) ...[
        find.text(what, findRichText: true),
        _labelled((label) => label == what),
      ],
      _labelled((label) => label.contains(what)),
      // Said by several parts together, such as a row with a title and a line.
      find.bySemanticsLabel(what is String ? RegExp(RegExp.escape(what)) : what),
      find.textContaining(what, findRichText: true),
    ];
    for (final finder in tries) {
      final seen = finder.hitTestable();
      if (seen.evaluate().isNotEmpty) return seen;
    }
    return tries.first.hitTestable();
  }

  /// Things by the label they give themselves. The finder of Flutter goes by
  /// what ends up in the tree for screen readers, where a label also belongs
  /// to the silent row around a button, and the middle of that is no button.
  Finder _labelled(bool Function(String label) fits) => find.byWidgetPredicate(
    (widget) => widget is Semantics && fits(widget.properties.label ?? ''),
    description: 'label',
  );

  /// Fields by the label above them, or by the words that wait inside.
  Finder _fields(Pattern label) {
    bool says(String? text) =>
        text != null && (label is String ? text == label : text.contains(label));
    return find.byElementPredicate((element) {
      if (element.widget is! EditableText) return false;
      var found = false;
      element.visitAncestorElements((above) {
        final texts = switch (above.widget) {
          Entry(:final label, :final hint) => [label, hint],
          TextField(:final decoration?) => [decoration.hintText, decoration.labelText],
          Semantics(:final properties) => [properties.label],
          _ => const <String?>[],
        };
        found = texts.any(says);
        return !found && above.widget is! Scrollable;
      });
      return found;
    }, description: 'field "${_say(label)}"').hitTestable();
  }

  String _say(Pattern what) => what is RegExp ? what.pattern : '$what';

  String _page() => 'There is:\n${heard().join('\n')}';

  /// What of it has [what] in it, without looking any further down.
  Iterable<String> hears(String what) => heard().where((line) => line.contains(what));

  /// Everything a screen reader would say, from top to bottom. What can be
  /// tapped stands in brackets.
  List<String> heard() {
    final root = tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;
    final lines = <String>[];
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.flagsCollection.isHidden) return;
      final said = [data.label, data.value].where((s) => s.isNotEmpty).join(' = ');
      final text = said.replaceAll('\n', ' / ');
      if (text.isNotEmpty) lines.add(data.hasAction(SemanticsAction.tap) ? '[$text]' : text);
      // What is merged has just been said.
      if (node.mergeAllDescendantsIntoThisNode) return;
      for (final child in node.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)) {
        visit(child);
      }
    }

    visit(root);
    return lines;
  }
}

/// The largest thing on top that scrolls up and down.
ScrollPosition? pageOnTop(WidgetTester tester) {
  final pages = [
    for (final element in find.byType(Scrollable).hitTestable().evaluate())
      if ((element as StatefulElement).state case final ScrollableState state
          when state.position.axis == Axis.vertical && state.position.hasContentDimensions)
        state.position,
  ]..sort((a, b) => b.viewportDimension.compareTo(a.viewportDimension));
  return pages.firstOrNull;
}
