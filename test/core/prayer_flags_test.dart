import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/celebrate.dart';

/// Hangs a string of flags for eight seconds, one frame every [frame], and says
/// how deep the lowest of them comes down.
Future<double> _depth(WidgetTester tester, Duration frame) async {
  const paper = Key('paper');
  await tester.pumpWidget(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: paper,
          child: SizedBox(
            width: 390,
            height: 260,
            child: Align(
              alignment: Alignment.topCenter,
              child: PrayerFlags(height: 90, flags: 13, sag: .12),
            ),
          ),
        ),
      ),
    ),
  );
  for (var t = Duration.zero; t < const Duration(seconds: 8); t += frame) {
    await tester.pump(frame);
  }
  final sheet = tester.renderObject<RenderRepaintBoundary>(find.byKey(paper));
  final lowest = await tester.runAsync(() async {
    final image = await sheet.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    for (var y = image.height - 1; y >= 0; y--) {
      for (var x = 0; x < image.width; x++) {
        if (bytes.getUint8((y * image.width + x) * 4 + 3) > 40) return y.toDouble();
      }
    }
    return 0.0;
  });
  await tester.pumpWidget(const SizedBox());
  return lowest!;
}

void main() {
  testWidgets('the flags hang as deep on a slow phone as on a quick one', (tester) async {
    final slow = await _depth(tester, const Duration(milliseconds: 80));
    final usual = await _depth(tester, const Duration(microseconds: 16667));
    final quick = await _depth(tester, const Duration(microseconds: 8333));
    expect(usual, inInclusiveRange(70, 105));
    expect(slow, closeTo(usual, 10));
    expect(quick, closeTo(usual, 6));
  });
}
