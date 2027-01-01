import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/ui/trail_mark.dart';

import '../support/shot.dart';

void main() {
  testWidgets('mark', (tester) async {
    usePhone(tester, size: const Size(760, 560));
    Widget tile(
      Color ground, {
      double size = 160,
      double share = .62,
      double round = .23,
      Color sky = TrailMark.capYellow,
      Color trail = const Color(0xFF14202A),
    }) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: ground, borderRadius: BorderRadius.circular(size * round)),
      child: TrailMark(height: size * share, sky: sky, trail: trail),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xFFE6EAED),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  tile(const Color(0xFF14202A)),
                  tile(const Color(0xFF1F5C7A)),
                  tile(const Color(0xFFF6F8F9)),
                  tile(const Color(0xFF2E6F62)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  tile(const Color(0xFF14202A), size: 96),
                  tile(const Color(0xFF1F5C7A), size: 96),
                  tile(const Color(0xFF14202A), size: 48),
                  tile(const Color(0xFF1F5C7A), size: 48),
                  tile(const Color(0xFF14202A), size: 28),
                  tile(const Color(0xFF1F5C7A), size: 28),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final t in [0.0, .2, .4, .6, .8, 1.0]) TrailMark(height: 130, t: t),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await shoot(tester, 'mark');
  });
}
