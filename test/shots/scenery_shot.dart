import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/scenery/light.dart';
import 'package:trekperience/core/scenery/scene.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';

// Run with: flutter test test/shots/scenery_shot.dart
// Draws a contact sheet of every landform to build/shots/scenery_*.png.
void main() {
  const scenes = {
    'kedarkantha': SceneSpec(
      seed: 11,
      land: Landform.alpine,
      ground: Ground.snow,
      flora: Flora.conifer,
      landmarks: {Landmark.tents, Landmark.prayerFlags},
      hour: 6.6,
      relief: .62,
      snowline: .85,
    ),
    'lakes': SceneSpec(
      seed: 23,
      land: Landform.alpine,
      ground: Ground.meadow,
      flora: Flora.blossom,
      landmarks: {Landmark.lake},
      hour: 10,
      relief: .7,
      snowline: .45,
      rock: Rock.slate,
    ),
    'chadar': SceneSpec(
      seed: 5,
      land: Landform.canyon,
      ground: Ground.ice,
      landmarks: {Landmark.river},
      hour: 8.3,
      relief: .8,
      snowline: .45,
      rock: Rock.ochre,
    ),
    'markha': SceneSpec(
      seed: 8,
      land: Landform.canyon,
      ground: Ground.scree,
      landmarks: {Landmark.monastery, Landmark.prayerFlags},
      hour: 16.6,
      relief: .7,
      snowline: .3,
      rock: Rock.ochre,
    ),
    'harishchandragad': SceneSpec(
      seed: 31,
      land: Landform.mesa,
      ground: Ground.meadow,
      flora: Flora.broadleaf,
      air: Air.rain,
      landmarks: {Landmark.waterfall, Landmark.fort},
      hour: 11,
      relief: .8,
      rock: Rock.basalt,
    ),
    'rajmachi': SceneSpec(
      seed: 14,
      land: Landform.mesa,
      ground: Ground.meadow,
      flora: Flora.broadleaf,
      landmarks: {Landmark.fort},
      hour: 21.5,
      relief: .7,
      rock: Rock.basalt,
    ),
    'dzukou': SceneSpec(
      seed: 44,
      land: Landform.rolling,
      ground: Ground.meadow,
      flora: Flora.blossom,
      air: Air.mist,
      hour: 7.2,
      relief: .7,
    ),
    'dayara': SceneSpec(
      seed: 19,
      land: Landform.rolling,
      ground: Ground.meadow,
      flora: Flora.conifer,
      hour: 17.6,
      relief: .6,
      snowline: .8,
      landmarks: {Landmark.tents},
    ),
    'gokarna': SceneSpec(
      seed: 7,
      land: Landform.coast,
      ground: Ground.sand,
      flora: Flora.palm,
      landmarks: {Landmark.sea},
      hour: 18.0,
      relief: .7,
      rock: Rock.laterite,
    ),
    'rootbridge': SceneSpec(
      seed: 3,
      land: Landform.jungle,
      ground: Ground.forestFloor,
      flora: Flora.broadleaf,
      air: Air.mist,
      landmarks: {Landmark.rootBridge, Landmark.waterfall, Landmark.river},
      hour: 9,
      relief: .8,
    ),
    'sandakphu': SceneSpec(
      seed: 27,
      land: Landform.alpine,
      ground: Ground.meadow,
      flora: Flora.rhododendron,
      landmarks: {Landmark.prayerFlags},
      hour: 5.9,
      relief: .8,
      snowline: .9,
    ),
    'tungnath': SceneSpec(
      seed: 52,
      land: Landform.alpine,
      ground: Ground.scree,
      flora: Flora.none,
      air: Air.cloud,
      landmarks: {Landmark.temple, Landmark.steps},
      hour: 13,
      relief: .5,
      snowline: .6,
    ),
  };

  testWidgets('contact sheet', (tester) async {
    await tester.runAsync(() async {
      const cell = Size(360, 460);
      const scale = 1.0;
      const cols = 4;
      final rows = (scenes.length / cols).ceil();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)..scale(scale);
      var i = 0;
      final watch = Stopwatch();
      for (final e in scenes.entries) {
        final at = Offset(
          (i % cols) * (cell.width + 8),
          (i ~/ cols) * (cell.height + 8),
        );
        canvas
          ..save()
          ..translate(at.dx, at.dy);
        watch.start();
        final scene = Scene(e.value, cell);
        watch.stop();
        scene.paint(
          canvas,
          SceneMoment(
            light: Light.at(e.value.hour, e.value.air),
            time: 3.2,
            trekker: .42,
          ),
        );
        canvas.restore();
        i++;
      }
      // ignore: avoid_print
      print(
        'average build ${watch.elapsedMicroseconds / scenes.length / 1000} ms',
      );
      final image = await recorder.endRecording().toImage(
        ((cell.width + 8) * cols * scale).round(),
        ((cell.height + 8) * rows * scale).round(),
      );
      final png = await image.toByteData(format: ImageByteFormat.png);
      File('build/shots/scenery_sheet.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
