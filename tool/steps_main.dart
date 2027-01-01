// Draws one thing after another and says which, to find out what an emulator
// does not survive. Begins with the step named in the route: /7.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/milestone.dart';
import 'package:trekperience/main.dart' as app;

final _steps = <(String, Widget Function())>[
  (
    'words',
    () => const Center(child: Text('Namaste नमस्ते 1,424 m', style: TextStyle(fontSize: 30))),
  ),
  (
    'shapes',
    () => _draw((canvas, size) {
      canvas.drawRect(const Rect.fromLTWH(10, 60, 90, 90), _ink(1));
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(120, 60, 90, 90), const Radius.circular(20)),
        _ink(2),
      );
      canvas.drawCircle(const Offset(290, 105), 45, _ink(3));
      canvas.drawPath(_hill(size, 300), _ink(4));
    }),
  ),
  (
    'clips',
    () => _draw((canvas, size) {
      canvas
        ..save()
        ..clipPath(_hill(size, 200))
        ..drawRect(Offset.zero & size, _ink(1))
        ..restore()
        ..save()
        ..clipRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(40, 40, 200, 100), const Radius.circular(30)),
        )
        ..drawRect(Offset.zero & size, _ink(5))
        ..restore();
    }),
  ),
  (
    'gradients',
    () => _draw((canvas, size) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), _many, _stops),
      );
      canvas.drawCircle(
        const Offset(180, 200),
        120,
        Paint()..shader = ui.Gradient.radial(const Offset(180, 200), 120, _many, _stops),
      );
      canvas.drawCircle(
        const Offset(180, 500),
        120,
        Paint()..shader = ui.Gradient.sweep(const Offset(180, 500), _many, _stops),
      );
    }),
  ),
  (
    'strokes',
    () => _draw((canvas, size) {
      for (var i = 1; i < 12; i++) {
        canvas.drawPath(
          _hill(size, i * 50),
          _ink(i)
            ..style = PaintingStyle.stroke
            ..strokeWidth = i / 2
            ..strokeCap = StrokeCap.round,
        );
      }
    }),
  ),
  (
    'vertices',
    () => _draw((canvas, size) {
      final random = math.Random(4), corners = Float32List(6 * 3000), colours = Int32List(3 * 3000);
      for (var i = 0; i < corners.length; i += 2) {
        corners[i] = random.nextDouble() * size.width;
        corners[i + 1] = random.nextDouble() * size.height;
        colours[i ~/ 2] = 0xFF000000 | random.nextInt(0xFFFFFF);
      }
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, corners, colors: colours),
        BlendMode.dst,
        Paint(),
      );
    }),
  ),
  (
    'points',
    () => _draw((canvas, size) {
      final random = math.Random(4);
      final spots = Float32List.fromList([
        for (var i = 0; i < 4000; i++) random.nextDouble() * (i.isEven ? size.width : size.height),
      ]);
      canvas
        ..drawRawPoints(ui.PointMode.points, spots, _ink(1)..strokeWidth = 4)
        ..drawRawPoints(
          ui.PointMode.points,
          spots,
          _ink(2)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        )
        ..drawRawPoints(
          ui.PointMode.lines,
          spots,
          _ink(3)
            ..strokeWidth = 1
            ..strokeCap = StrokeCap.round,
        );
    }),
  ),
  (
    'layers',
    () => _draw((canvas, size) {
      canvas.saveLayer(Offset.zero & size, Paint()..color = const Color(0x80000000));
      canvas.drawPath(_hill(size, 200), _ink(1));
      canvas.saveLayer(
        const Rect.fromLTWH(20, 300, 300, 200),
        Paint()..blendMode = BlendMode.dstOut,
      );
      canvas.drawCircle(const Offset(160, 400), 80, _ink(2));
      canvas
        ..restore()
        ..restore();
    }),
  ),
  (
    'tinted layer',
    () => _draw((canvas, size) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..colorFilter = const ColorFilter.mode(Color(0xFF3366CC), BlendMode.srcIn),
      );
      canvas.drawPath(_hill(size, 200), _ink(1));
      canvas.restore();
    }),
  ),
  (
    'blurs',
    () => _draw((canvas, size) {
      canvas
        ..drawPath(
          _hill(size, 200),
          _ink(1)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(60, 60, 200, 100), const Radius.circular(20)),
          _ink(2)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
        )
        ..drawShadow(_hill(size, 400), Colors.black, 8, false);
    }),
  ),
  (
    'soft light',
    () => _draw((canvas, size) {
      canvas.drawPath(_hill(size, 100), _ink(1));
      for (final (i, mode) in const [
        BlendMode.multiply,
        BlendMode.plus,
        BlendMode.screen,
        BlendMode.softLight,
        BlendMode.overlay,
      ].indexed) {
        canvas.drawRect(Rect.fromLTWH(i * 70, 0, 60, size.height), _ink(i + 2)..blendMode = mode);
      }
    }),
  ),
  ('a small kept picture', () => _draw((canvas, size) => _kept(canvas, const Size(200, 200), 1))),
  ('a large kept picture', () => _draw((canvas, size) => _kept(canvas, size, 3))),
  ('a huge kept picture', () => _draw((canvas, size) => _kept(canvas, const Size(1365, 700), 3))),
  (
    'a woven picture',
    () => _draw((canvas, size) {
      final image = _picture(size, 2);
      final corners = [
        Offset.zero,
        Offset(size.width, 0),
        Offset(0, size.height),
        Offset(size.width, size.height),
      ];
      canvas.drawVertices(
        ui.Vertices(
          ui.VertexMode.triangles,
          corners,
          textureCoordinates: corners,
          colors: const [Colors.white, Colors.amber, Colors.white, Colors.amber],
          indices: const [0, 1, 2, 1, 2, 3],
        ),
        BlendMode.modulate,
        Paint()
          ..shader = ui.ImageShader(
            image,
            ui.TileMode.clamp,
            ui.TileMode.clamp,
            Matrix4.diagonal3Values(.5, .5, 1).storage,
            filterQuality: FilterQuality.low,
          ),
      );
    }),
  ),
  ('a milestone', () => const Center(child: RoadStone(cap: Colors.orange, width: 160))),
  ('a landscape that stands still', () => Diorama(scene: _spec, alive: false)),
  ('a living landscape', () => Diorama(scene: _spec)),
  ('a night', () => Diorama(scene: _spec.copyWith(hour: 23))),
  ('the map', () => const IndiaMap()),
  ('the app', () => const SizedBox()),
];

const _spec = SceneSpec(
  seed: 11,
  land: Landform.alpine,
  ground: Ground.meadow,
  flora: Flora.conifer,
  hour: 7,
  snowline: .5,
);
const _many = [
  Color(0xFF071C2E),
  Color(0xFF35507A),
  Color(0xFFE08A4A),
  Color(0xFFFFE3A8),
  Color(0xFFFFFFFF),
];
const _stops = [0.0, .3, .6, .85, 1.0];

Paint _ink(int i) => Paint()..color = HSLColor.fromAHSL(1, i * 67 % 360, .6, .5).toColor();

Path _hill(Size size, double top) {
  final path = Path()..moveTo(0, size.height);
  for (var x = 0.0; x <= size.width; x += 6) {
    path.lineTo(x, top + 40 * math.sin(x / 30) + 20 * math.cos(x / 11));
  }
  return path
    ..lineTo(size.width, size.height)
    ..close();
}

ui.Image _picture(Size size, double ratio) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(ratio);
  for (var i = 0; i < 6; i++) {
    canvas.drawPath(_hill(size, i * 60), _ink(i));
  }
  final picture = recorder.endRecording();
  return picture.toImageSync((size.width * ratio).ceil(), (size.height * ratio).ceil());
}

void _kept(Canvas canvas, Size size, double ratio) {
  final image = _picture(size, ratio);
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.low,
  );
}

Widget _draw(void Function(Canvas canvas, Size size) draw) =>
    SizedBox.expand(child: CustomPaint(painter: _Painter(draw)));

class _Painter extends CustomPainter {
  _Painter(this.draw);

  final void Function(Canvas canvas, Size size) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(_Painter old) => true;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) => _say('FAILED ${details.exception}');
  final from =
      int.tryParse(ui.PlatformDispatcher.instance.defaultRouteName.replaceAll('/', '')) ?? 0;
  for (final (i, (name, make)) in _steps.indexed) {
    if (i < from) continue;
    _say('$i, $name');
    if (i == _steps.length - 1) {
      await app.main();
    } else {
      runApp(
        MaterialApp(
          key: ValueKey(i),
          theme: TrailTheme.day,
          debugShowCheckedModeBanner: false,
          initialRoute: '/',
          routes: {'/': (_) => Scaffold(body: make())},
        ),
      );
    }
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(Duration(seconds: i == _steps.length - 1 ? 25 : 3));
    _say('$i is there');
  }
  _say('done');
}

// ignore: avoid_print
void _say(String what) => print('STEP $what');
