import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/role_scene.dart';
import 'package:trekperience/core/scenery/light.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/scene_header.dart';
import 'package:trekperience/domain/role.dart';

import '../support/shot.dart';

/// The words on a scene are read outdoors, often around noon.
void main() {
  setUpAll(loadFonts);
  setUp(muteSensors);

  Future<void> show(WidgetTester tester, Role role, double hour, String title) => tester.pumpWidget(
    MaterialApp(
      theme: TrailTheme.day,
      home: Scaffold(
        body: CustomScrollView(
          slivers: [
            SceneHeader(
              scene: role.scene,
              hour: hour,
              title: title,
              kicker: const Text('Friday, 1 January'),
              detail: '2 incidents open, 3 batches out',
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 2000)),
          ],
        ),
      ),
    ),
  );

  Future<ByteData> look(WidgetTester tester, Rect part) async => (await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(part);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return bytes!;
  }))!;

  /// How bright it is right where the letters of [text] stand, as the 95th of
  /// 100 points from dark to bright, or from bright to dark for dark letters.
  Future<double> behind(WidgetTester tester, String text, {required bool white}) async {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    final box = tester.getRect(find.text(text));
    final written = await look(tester, box);
    // The same words without their ink. Painted without building, which would
    // bring the ink back.
    void paint(InlineSpan words) {
      paragraph.text = words;
      tester.binding.rootPipelineOwner
        ..flushLayout()
        ..flushCompositingBits()
        ..flushPaint();
    }

    final words = paragraph.text as TextSpan;
    paint(
      TextSpan(
        text: text,
        style: words.style!.copyWith(color: Colors.transparent),
      ),
    );
    final blank = await look(tester, box);
    paint(words);
    final shades = [
      for (var i = 0; i < blank.lengthInBytes; i += 4)
        if ((written.getUint8(i + 1) - blank.getUint8(i + 1)).abs() > 12)
          Color.fromARGB(
            255,
            blank.getUint8(i),
            blank.getUint8(i + 1),
            blank.getUint8(i + 2),
          ).computeLuminance(),
    ]..sort();
    expect(shades.length, greaterThan(200), reason: 'The letters of "$text" were not found');
    return shades[((white ? .95 : .05) * (shades.length - 1)).round()];
  }

  Future<void> expectReadable(WidgetTester tester, Role role, double hour, String text) async {
    final white = Light.at(hour, role.scene.air).wantsWhiteText;
    final shade = await behind(tester, text, white: white);
    final ink = white ? 1.0 : const Color(0xFF0E1D26).computeLuminance();
    expect(
      (math.max(shade, ink) + .05) / (math.min(shade, ink) + .05),
      greaterThan(4.5),
      reason: '"$text" over the scene of ${role.label} at $hour',
    );
  }

  for (final role in Role.values) {
    testWidgets('the words of a ${role.label} can be read at any hour', (tester) async {
      usePhone(tester, ratio: 1);
      tester.view.padding = const FakeViewPadding(top: 47);
      const long = 'Good afternoon, Venkatalakshmi';
      for (var hour = 0.0; hour < 24; hour += 1.5) {
        for (final title in const ['Namaste, Ananya', long]) {
          await show(tester, role, hour, title);
          await tester.pump(const Duration(seconds: 1));
          await expectReadable(tester, role, hour, 'Friday, 1 January');
          await expectReadable(tester, role, hour, title);
          await expectReadable(tester, role, hour, '2 incidents open, 3 batches out');
        }
        // And when it has folded into a bar.
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable)).position..jumpTo(600);
        await tester.pump();
        await expectReadable(tester, role, hour, long);
        scroll.jumpTo(0);
      }
    });
  }
}
