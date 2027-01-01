import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/features/trek/sky_bar.dart';

import '../support/whole_app.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('going back from a page that was scrolled covers none of its text', (tester) async {
    final app = await WholeApp.start(tester, as: 'u-ananya');
    await app.go(Routes.explore, 3);
    for (final by in [500.0, 120.0]) {
      await tester.tap(find.bySemanticsLabel(RegExp('^Brahmatal,')).first);
      await letSettle(tester, 2);
      await tester.drag(find.byType(CustomScrollView).last, Offset(0, -by));
      await letSettle(tester, 1);
      final bar = tester
          .getRect(find.descendant(of: find.byType(SkyBar), matching: find.byType(Material)).first)
          .bottom;
      final before = await _pixels(tester);
      app.router.pop();
      // The flight is measured in one frame and seen in the next. No time has
      // passed yet, so the page itself has not moved.
      await tester.pump();
      await tester.pump();
      final after = await _pixels(tester);
      expect(
        _changed(before, after, from: bar + 4, to: bar + 160),
        lessThan(.02),
        reason: 'scrolled by $by, the bar ends at $bar',
      );
      await letSettle(tester, 2);
    }
  });
}

/// What is on the screen now, four bytes for every point.
Future<ByteData> _pixels(WidgetTester tester) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final view = tester.view;
  return (await tester.runAsync(() async {
    final image = await layer.toImage(
      Offset.zero & view.physicalSize,
      pixelRatio: 1 / view.devicePixelRatio,
    );
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!;
  }))!;
}

/// The share of the points between two heights that look different.
double _changed(ByteData a, ByteData b, {required double from, required double to}) {
  const wide = 390;
  var changed = 0, all = 0;
  for (var y = from.round(); y < to; y++) {
    for (var x = 0; x < wide; x++) {
      final i = (y * wide + x) * 4;
      all++;
      if ((a.getUint8(i) - b.getUint8(i)).abs() > 40) changed++;
    }
  }
  return changed / all;
}
