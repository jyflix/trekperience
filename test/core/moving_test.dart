import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/role_shell.dart';
import 'package:trekperience/core/motion/ascend.dart';
import 'package:trekperience/core/motion/pages.dart';
import 'package:trekperience/core/motion/travel.dart';

import '../support/kit.dart';

/// How pages, tabs and their contents come and go.
void main() {
  setUpAll(loadFonts);

  /// How much of [text] can be seen, all its fades taken together.
  double shown(WidgetTester tester, String text) {
    final around = find.ancestor(of: find.text(text), matching: find.byType(FadeTransition));
    final before = find.ancestor(of: find.text(text), matching: find.byType(Opacity));
    return tester.widgetList<FadeTransition>(around).fold(1.0, (all, w) => all * w.opacity.value) *
        tester.widgetList<Opacity>(before).fold(1.0, (all, w) => all * w.opacity);
  }

  group('what climbs in with a page', () {
    Widget rows(ScrollController scroll) => ListView.builder(
      controller: scroll,
      itemExtent: 80,
      itemCount: 60,
      itemBuilder: (_, i) => Ascend(child: Text('Row $i')),
    );

    testWidgets('does so when the page opens', (tester) async {
      await pumpPart(tester, rows(ScrollController()));
      expect(shown(tester, 'Row 0'), 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown(tester, 'Row 0'), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 700));
      expect(shown(tester, 'Row 0'), 1);
    });

    testWidgets('is simply there once somebody has scrolled, on the way back too', (tester) async {
      final scroll = ScrollController();
      await pumpPart(tester, rows(scroll));
      await tester.pump(const Duration(seconds: 1));
      scroll.jumpTo(2400);
      await tester.pump();
      expect(shown(tester, 'Row 31'), 1);
      scroll.jumpTo(0);
      await tester.pump();
      expect(shown(tester, 'Row 0'), 1);
    });

    testWidgets('still climbs on a later page of a pager', (tester) async {
      await pumpPart(
        tester,
        PageView(
          controller: PageController(initialPage: 2),
          children: [for (var i = 0; i < 4; i++) Ascend(child: Text('Page $i'))],
        ),
      );
      expect(shown(tester, 'Page 2'), 0);
      await tester.pump(const Duration(seconds: 1));
      expect(shown(tester, 'Page 2'), 1);
    });
  });

  group('a page', () {
    Future<void Function({required bool second})> open(WidgetTester tester) async {
      late StateSetter set;
      var both = false;
      await pumpPart(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            set = setState;
            return Navigator(
              pages: [
                const AscendPage<void>(
                  key: ValueKey(1),
                  child: Center(child: Text('Camp')),
                ),
                if (both)
                  const AscendPage<void>(
                    key: ValueKey(2),
                    child: Center(child: Text('Summit')),
                  ),
              ],
              onDidRemovePage: (_) {},
            );
          },
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      return ({required second}) => set(() => both = second);
    }

    testWidgets('turned round on its way in goes back from where it is', (tester) async {
      final go = await open(tester);
      go(second: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final before = shown(tester, 'Summit');
      final where = tester.getTopLeft(find.text('Summit')).dy;
      expect(before, inExclusiveRange(.1, 1));
      go(second: false);
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        expect(shown(tester, 'Summit'), closeTo(before, .16), reason: '$i ms on');
        expect(tester.getTopLeft(find.text('Summit')).dy, closeTo(where, 12), reason: '$i ms on');
        await tester.pump(const Duration(milliseconds: 1));
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Summit'), findsNothing);
      expect(shown(tester, 'Camp'), 1);
    });
  });

  group('tabs', () {
    Future<ValueNotifier<int>> open(WidgetTester tester, {bool still = false}) async {
      final index = ValueNotifier(0);
      await pumpPart(
        tester,
        still: still,
        ValueListenableBuilder(
          valueListenable: index,
          builder: (_, at, _) =>
              TabStage(index: at, children: const [Text('Home'), Text('Explore'), Text('Trail')]),
        ),
      );
      return index;
    }

    testWidgets('leave before the next one arrives', (tester) async {
      final index = await open(tester);
      index.value = 1;
      await tester.pump();
      expect((shown(tester, 'Home'), shown(tester, 'Explore')), (1, 0));
      await tester.pump(const Duration(milliseconds: 60));
      // The two are never read one through the other.
      expect(shown(tester, 'Home') + shown(tester, 'Explore'), lessThan(1));
      await tester.pump(const Duration(milliseconds: 400));
      expect(shown(tester, 'Explore'), 1);
      expect(find.text('Home'), findsNothing);
    });

    testWidgets('changed back half-way do not blink', (tester) async {
      final index = await open(tester);
      index.value = 1;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final home = shown(tester, 'Home');
      expect(home, inExclusiveRange(0, 1));
      index.value = 0;
      await tester.pump();
      expect(shown(tester, 'Home'), closeTo(home, .01));
      await tester.pump(const Duration(milliseconds: 400));
      expect(shown(tester, 'Home'), 1);
    });

    testWidgets('are there at once with less motion', (tester) async {
      final index = await open(tester, still: true);
      index.value = 2;
      await tester.pump();
      expect(shown(tester, 'Trail'), 1);
    });
  });

  testWidgets('the sunrise over a refresh stands still with less motion', (tester) async {
    /// Pulls a page down, and says whether anything still moves once the page
    /// has come to rest and only waits for its news.
    Future<bool> movesWhileWaiting({required bool still}) async {
      await pumpPart(
        tester,
        still: still,
        CustomScrollView(
          key: UniqueKey(),
          physics: SunRefresh.physics,
          slivers: [
            SunRefresh(onRefresh: () => Future<void>.delayed(const Duration(seconds: 6))),
            const SliverToBoxAdapter(child: SizedBox(height: 900, child: Text('Treks'))),
          ],
        ),
      );
      final finger = await tester.startGesture(tester.getCenter(find.byType(CustomScrollView)));
      for (var i = 0; i < 50; i++) {
        await finger.moveBy(const Offset(0, 14));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.bySemanticsLabel('Refreshing'), findsOneWidget);
      final moves = tester.binding.transientCallbackCount > 0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.bySemanticsLabel('Refreshing'), findsNothing);
      return moves;
    }

    expect(await movesWhileWaiting(still: false), isTrue);
    expect(await movesWhileWaiting(still: true), isFalse);
  });
}
