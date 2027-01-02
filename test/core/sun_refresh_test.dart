import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/travel.dart';

import '../support/app.dart';
import '../support/kit.dart';
import '../support/moments.dart';

void main() {
  testWidgets('pulled down, the sun rises until the answer is there', (tester) async {
    var asked = 0;
    final answer = Completer<void>();
    await pumpPart(tester, _page(header: 200, onRefresh: () => (asked++, answer.future).$2));
    final finger = await carry(tester, const Offset(160, 300), const Offset(0, 320), ms: 480);
    expect(asked, 1);
    await finger.up();
    await letSettle(tester, 2);
    expect(_listTop(tester), 200 + 84, reason: 'It waits with the sun over it');
    answer.complete();
    await letSettle(tester, 2);
    expect(_listTop(tester), 200);
    expect(asked, 1);
  });

  // With large letters the picture at the top of home fills a small phone nearly
  // to its foot, and the sun would reach past it.
  for (final header in const [500.0, 560.0, 600.0, 620.0]) {
    testWidgets('a picture of $header above it leaves the sun what room there is', (tester) async {
      final answer = Completer<void>();
      await pumpPart(tester, _page(header: header, onRefresh: () => answer.future));
      final finger = await carry(tester, const Offset(160, 260), const Offset(0, 370), ms: 480);
      // Every frame is laid out on the way, and too much of it would throw.
      await frames(tester, 400);
      await finger.up();
      await letSettle(tester, 2);
      answer.complete();
      await letSettle(tester, 2);
      expect(_listTop(tester, offstage: true), header);
    });
  }
}

Widget _page({required double header, required Future<void> Function() onRefresh}) =>
    CustomScrollView(
      physics: SunRefresh.physics,
      slivers: [
        SliverPersistentHeader(pinned: true, delegate: _Header(header)),
        SunRefresh(onRefresh: onRefresh),
        const SliverToBoxAdapter(child: SizedBox(key: ValueKey('list'), height: 900)),
      ],
    );

double _listTop(WidgetTester tester, {bool offstage = false}) =>
    tester.getTopLeft(find.byKey(const ValueKey('list'), skipOffstage: !offstage)).dy;

/// As on home: it folds to a bar when the page is scrolled, and stays.
class _Header extends SliverPersistentHeaderDelegate {
  const _Header(this.maxExtent);

  @override
  final double maxExtent;

  @override
  double get minExtent => 56;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) => const SizedBox.expand();

  @override
  bool shouldRebuild(_Header old) => old.maxExtent != maxExtent;
}
