import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/core/scenery/light.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/core/ui/scene_header.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/community/ride_painter.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);
  testWidgets('ride study', (tester) async {
    usePhone(tester, size: const Size(1100, 620));
    const a = SceneSpec(
      seed: 14,
      land: Landform.mesa,
      ground: Ground.meadow,
      flora: Flora.broadleaf,
      landmarks: {Landmark.fort},
      hour: 10,
      relief: .7,
    );
    const b = SceneSpec(
      seed: 29,
      land: Landform.alpine,
      ground: Ground.snow,
      flora: Flora.rhododendron,
      landmarks: {Landmark.lake},
      hour: 7.5,
      relief: .72,
      snowline: .9,
    );
    Widget ride(String mode, SceneSpec scene, List<RideSeat> seats) {
      final light = Light.at(scene.hour, scene.air);
      return SizedBox(
        width: 350,
        height: 196,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 24,
              child: Diorama(scene: scene, alive: false),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 58,
              child: CustomPaint(painter: RoadPainter(light, rails: mode == 'Train')),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 38,
              top: 20,
              child: CustomPaint(
                painter: RidePainter(mode: mode, seats: seats, light: light, unit: 92),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              height: 30,
              child: RidgeEdge(color: Colors.white),
            ),
          ],
        ),
      );
    }

    RideSeat s(Role r, String id, {bool me = false}) => RideSeat(cap: r, coat: coatOf(id), me: me);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: Colors.white,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ride('Shared cab', a, [
                s(Role.member, 'u-omkar'),
                s(Role.member, 'u-ananya', me: true),
                const RideSeat(),
              ]),
              ride('Bus', a.copyWith(hour: 18.2), [
                s(Role.member, 'u-divya'),
                s(Role.leader, 'u-anita'),
                const RideSeat(),
                const RideSeat(),
              ]),
              ride('Train', b, [s(Role.member, 'u-imran'), const RideSeat(), const RideSeat()]),
              ride('Shared cab', b.copyWith(hour: 21), [
                s(Role.member, 'u-omkar'),
                s(Role.member, 'u-ananya'),
                s(Role.organiser, 'u-x'),
                s(Role.explorer, 'u-yy'),
                const RideSeat(),
              ]),
              ride('Train', b.copyWith(hour: 20), [
                s(Role.member, 'u-imran'),
                s(Role.leader, 'u-a'),
                s(Role.member, 'u-b', me: true),
                const RideSeat(),
              ]),
              ride('Bus', b.copyWith(hour: 5), [s(Role.member, 'u-divya'), const RideSeat()]),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await shoot(tester, 'community_ride_study');
  });
}
