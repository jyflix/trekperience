import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/theme/palette.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/stone_road.dart';
import 'package:trekperience/domain/role.dart';

import '../support/shot.dart';

/// Steps as milestones: none done, part of the way, moving on, all done, and
/// the narrowest phone with large text.
void main() {
  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    testWidgets('the road of stones, ${dark ? 'dark' : 'day'}', (tester) async {
      usePhone(tester, size: const Size(390, 940));
      final done = ValueNotifier(1);
      addTearDown(done.dispose);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? TrailTheme.dark : TrailTheme.day,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
              child: Column(
                children: [
                  _ready(0),
                  const SizedBox(height: 26),
                  ValueListenableBuilder(valueListenable: done, builder: (_, n, _) => _ready(n)),
                  const SizedBox(height: 26),
                  StoneRoad(
                    cap: Role.leader.cap,
                    stops: const [
                      RoadStop('Raised', done: true, detail: '5:42 am'),
                      RoadStop('Seen', done: true, detail: '5:44 am'),
                      RoadStop('Help on the way'),
                      RoadStop('Closed'),
                    ],
                  ),
                  const SizedBox(height: 26),
                  _ready(4),
                  const SizedBox(height: 26),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 280,
                      child: MediaQuery(
                        data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
                        child: _ready(2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      done.value = 2;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      await shoot(tester, 'road_${dark ? 'dark' : 'day'}');
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  }
}

Widget _ready(int n) => StoneRoad(
  stops: [
    for (final (i, (label, icon)) in const [
      ('About you', Icons.person_outline_rounded),
      ('Emergency contact', Icons.call_outlined),
      ('Health', Icons.favorite_border_rounded),
      ('ID and promise', Icons.badge_outlined),
    ].indexed)
      RoadStop(label, icon: icon, done: i < n, detail: i == n ? '2 min' : null, onTap: () {}),
  ],
);
