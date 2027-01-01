import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart' show CustomPaint, CustomPainter;
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/scenery/light.dart';
import 'package:trekperience/core/scenery/plates.dart';
import 'package:trekperience/core/scenery/scene.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/data/catalog/scenes.dart';

const _size = Size(300, 260);

/// What is to be seen, as red, green, blue and alpha for every point.
Future<Uint8List> _seen(void Function(Canvas canvas) paint, [Size size = _size]) async {
  final recorder = PictureRecorder();
  paint(Canvas(recorder)..scale(2));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt() * 2, size.height.toInt() * 2);
  final data = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return data;
}

/// Looks at [hour] and tells whether it has come to rest.
class _Painter extends CustomPainter {
  _Painter(this.plates, this.hour, this.look) : super(repaint: plates);

  final Plates plates;
  final double hour;
  final void Function(bool isAtRest) look;

  @override
  void paint(Canvas canvas, Size size) => look(plates.turnTo(hour, 2));

  @override
  bool shouldRepaint(_Painter old) => old.hour != hour;
}

void main() {
  test('are made once, and anew for another light', () {
    final canvas = Canvas(PictureRecorder());
    final plates = Plates();
    var made = 0;
    void lay() => plates.lay(canvas, 'hill', Offset.zero & _size, (_) => made++);

    expect(plates.turnTo('morning', 2), isTrue);
    lay();
    lay();
    expect((made, plates.count), (1, 1));

    expect(plates.turnTo('noon', 2), isFalse, reason: 'the sun may well go on moving');
    expect(plates.count, 0, reason: 'nobody needs the morning any more');
    while (!plates.turnTo('noon', 2)) {}
    lay();
    expect(made, 2);

    expect(plates.turnTo('noon', 3), isFalse, reason: 'the window went to a finer screen');
    expect(plates.count, 0);
    plates.dispose();
  });

  testWidgets('wait until a scene has come to rest, and then see to it themselves', (tester) async {
    final plates = Plates();
    addTearDown(plates.dispose);
    var laid = 0, painted = 0;
    Future<void> show(double hour) => tester.pumpWidget(
      CustomPaint(painter: _Painter(plates, hour, (isAtRest) => isAtRest ? laid++ : painted++)),
    );

    await show(6);
    expect((laid, painted), (1, 0), reason: 'what just stands there is kept at once');
    for (var hour = 7.0; hour < 12; hour++) {
      await show(hour);
    }
    expect((laid, painted), (1, 5), reason: 'the sun is moving');
    await tester.pumpAndSettle();
    expect(laid, 2, reason: 'nobody had to ask');
    expect(painted, lessThan(13));
  });

  for (final land in Landform.values) {
    test('show ${land.name} as if it were painted, however the phone is tilted', () async {
      for (final (i, marks) in const [
        {Landmark.river, Landmark.tents, Landmark.prayerFlags, Landmark.fort},
        {Landmark.waterfall, Landmark.monastery, Landmark.rootBridge, Landmark.temple},
        {Landmark.steps},
      ].indexed) {
        final spec = SceneSpec(
          seed: 300 + land.index * 3 + i,
          land: land,
          ground: Ground.values[(land.index + i * 2) % Ground.values.length],
          flora: Flora.values[1 + (land.index + i) % (Flora.values.length - 1)],
          landmarks: marks,
        );
        final scene = Scene(spec, _size);
        final light = Light.at(9 + i * 4.5, spec.air);
        final plates = Plates()..turnTo(spec, 2);
        for (final tilt in const [Offset.zero, Offset(1, 1), Offset(-1, -1), Offset(1, -1)]) {
          final now = SceneMoment(light: light, time: 2, shift: tilt, trekker: .5);
          final painted = await _seen((canvas) => scene.paint(canvas, now));
          final laid = await _seen((canvas) => scene.paint(canvas, now, plates));
          // Fine edges may come out a hair different. A plate that is too small
          // would leave a whole strip of something else, and score 40 and more.
          final wide = _size.width.toInt() * 2, high = _size.height.toInt() * 2;
          for (var y = 0; y < high; y++) {
            var off = 0;
            for (var x = 0; x < wide; x++) {
              final at = (y * wide + x) * 4;
              for (var c = 0; c < 3; c++) {
                off += (painted[at + c] - laid[at + c]).abs();
              }
            }
            expect(off / wide / 3, lessThan(16), reason: '$marks, tilted by $tilt, in row $y');
          }
        }
        expect(plates.count, greaterThan(2));
        plates.dispose();
      }
    });
  }

  test('leave the turf on a table mountain whole, also as large as a tablet', () async {
    const size = Size(834, 1194);
    final spec = Scenes.all['harishchandragad']!;
    final scene = Scene(spec, size);
    final now = SceneMoment(light: Light.at(spec.hour, spec.air), time: 2);
    final plates = Plates()..turnTo(spec, 2);
    addTearDown(plates.dispose);
    final painted = await _seen((canvas) => scene.paint(canvas, now), size);
    final laid = await _seen((canvas) => scene.paint(canvas, now, plates), size);
    // Around the top of its thumb, where nothing moves.
    var gone = 0;
    for (var y = 800; y < 840; y++) {
      for (var x = 300; x < 380; x++) {
        final at = (y * size.width.toInt() * 2 + x) * 4;
        if ([for (var c = 0; c < 3; c++) (painted[at + c] - laid[at + c]).abs()]
            .any((d) => d > 20)) {
          gone++;
        }
      }
    }
    expect(gone, 0);
  });

  test('the breath of light over a scene is soft light', () async {
    for (final air in Air.values) {
      for (final hour in [2.0, 6.2, 9.0, 13.0, 18.4, 21.0]) {
        final light = Light.at(hour, air);
        final tied = light.tied;
        for (final (plain, toned) in [
          (light.skyTop, tied.skyTop),
          (light.skyLow, tied.skyLow),
          (light.lit(Matter.conifer), tied.lit(Matter.conifer)),
          (light.shaded(Matter.snow), tied.shaded(Matter.snow)),
        ]) {
          final seen = await _seen((canvas) {
            canvas
              ..drawColor(plain, BlendMode.src)
              ..drawColor(
                light.direct.withValues(alpha: .10 + .08 * light.night),
                BlendMode.softLight,
              );
          }, const Size(1, 1));
          for (final (i, want) in [toned.r, toned.g, toned.b].indexed) {
            expect(seen[i], closeTo(want * 255, 2.5), reason: '$air at $hour');
          }
        }
      }
    }
  });
}
