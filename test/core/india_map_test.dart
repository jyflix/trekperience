import 'dart:typed_data';

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/data/catalog/treks_data.dart';

import '../support/app.dart';
import '../support/kit.dart';
import '../support/moments.dart';

void main() {
  test('a place on the map is the same place on the globe', () {
    for (final trek in catalogTreks) {
      final there = IndiaGeometry.project(trek.high.lat, trek.high.lng);
      final back = IndiaGeometry.unproject(there);
      expect(back.lat, closeTo(trek.high.lat, 1e-6), reason: trek.id);
      expect(back.lng, closeTo(trek.high.lng, 1e-6), reason: trek.id);
    }
    expect(IndiaGeometry.stateAt(21.25, 81.63), IndiaGeometry.codeOf('Chhattisgarh'));
    expect(IndiaGeometry.stateAt(15, 65), isNull);
  });

  testWidgets('a screen reader is told what the map shows, and offered no tap', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: TrailTheme.day,
        home: const IndiaMap(drawIn: false, semanticLabel: 'Map of India, Sikkim lit'),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Map of India, Sikkim lit')),
      isNot(isSemantics(hasTapAction: true)),
    );
    semantics.dispose();
  });

  group('in a page that scrolls', () {
    final page = ScrollController();
    tearDownAll(page.dispose);
    final places = <({double lat, double lng})>[];
    MapFocus? focus;

    Future<Rect> open(WidgetTester tester, {MapFocus Function(String state)? onState}) async {
      places.clear();
      focus = null;
      await tester.pumpWidget(
        MaterialApp(
          theme: TrailTheme.day,
          home: StatefulBuilder(
            builder: (context, setState) => ListView(
              controller: page,
              children: [
                SizedBox(
                  height: 320,
                  child: IndiaMap(
                    drawIn: false,
                    focus: focus,
                    onLook: (at) => setState(() => focus = at),
                    onPlace: places.add,
                    onState: onState == null
                        ? null
                        : (state) => setState(() => focus = onState(state)),
                  ),
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      );
      return tester.getRect(find.byType(IndiaMap));
    }

    Future<void> pinch(WidgetTester tester, Offset at) async {
      final one = await tester.startGesture(at - const Offset(0, 20), pointer: 7);
      final two = await tester.startGesture(at + const Offset(0, 20), pointer: 8);
      for (var i = 0; i < 6; i++) {
        await one.moveBy(const Offset(0, -12));
        await two.moveBy(const Offset(0, 12));
        await tester.pump();
      }
      await one.up();
      await two.up();
      await letSettle(tester, 1);
    }

    testWidgets('one finger on the whole country scrolls the page', (tester) async {
      await open(tester);
      await tester.drag(find.byType(IndiaMap), const Offset(0, -120));
      await letSettle(tester, 1);
      expect(page.offset, greaterThan(50));
      expect(focus, isNull);
    });

    testWidgets('two fingers go closer, and then one moves it about', (tester) async {
      final frame = await open(tester);
      await pinch(tester, frame.center);
      expect(page.offset, 0);
      expect(focus!.zoom, greaterThan(2));

      await tester.tapAt(frame.center);
      await letSettle(tester, 1);
      final before = focus!;
      await tester.drag(find.byType(IndiaMap), const Offset(0, 90));
      await letSettle(tester, 1);
      expect(page.offset, 0);
      expect(focus!.lat, greaterThan(before.lat));
      expect(focus!.zoom, closeTo(before.zoom, 1e-9));

      await tester.tapAt(frame.center);
      await letSettle(tester, 1);
      expect(places, hasLength(2));
      expect(places.last.lat, greaterThan(places.first.lat));
      // What it says is where it looks.
      expect(places.last.lat, closeTo(focus!.lat, .01));
    });

    testWidgets('a place answers at once, and a second tap comes closer', (tester) async {
      final map = await open(tester);
      await tester.tapAt(map.center);
      await tester.pump();
      expect(places, hasLength(1));
      expect(focus, isNull);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(map.center);
      await letSettle(tester, 1);
      expect(places, hasLength(1));
      expect(focus?.zoom, closeTo(2.2, .01));
      // Long after the first one it is a tap like any other.
      await tester.tapAt(map.center);
      await letSettle(tester, 1);
      expect(places, hasLength(2));
    });

    testWidgets('a drag right after a tap moves the map from where it is', (tester) async {
      final map = await open(tester, onState: (_) => (lat: 11, lng: 77, zoom: 4));
      await pinch(tester, map.center);
      final before = focus!;
      await press(tester, map.center);
      await frames(tester, 160);
      final finger = await carry(tester, map.center, const Offset(0, 90), ms: 240);
      // The tap still waits for a second one. It must not go off under the hand and
      // take the map to the far south.
      await frames(tester, 600);
      await finger.up();
      await letSettle(tester, 2);
      expect(focus!.zoom, closeTo(before.zoom, 1e-9));
      expect(focus!.lat, greaterThan(before.lat));
      expect(focus!.lng, closeTo(before.lng, .01));
    });

    testWidgets('the sea is not a place', (tester) async {
      final frame = await open(tester);
      await tester.tapAt(frame.topLeft + const Offset(6, 300));
      await letSettle(tester, 1);
      expect(places, isEmpty);
    });
  });

  testWidgets('the land goes along with its pins when the room under it changes', (tester) async {
    usePhone(tester, size: const Size(360, 880));
    final paper = GlobalKey();

    /// The map with a strip of [room] under it, as somebody sees it.
    Future<Uint8List> seen(double room, {required String as}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TrailTheme.day,
          home: RepaintBoundary(
            key: paper,
            child: IndiaMap(
              key: ValueKey(as),
              drawIn: false,
              padding: EdgeInsets.only(bottom: room),
              pins: const [MapPin(id: 'triund', lat: 32.26, lng: 76.35, color: Color(0xFF2E9160))],
            ),
          ),
        ),
      );
      await letSettle(tester, 1);
      late Uint8List points;
      await tester.runAsync(() async {
        final image = await (paper.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
        points = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
      });
      return points;
    }

    await seen(20, as: 'the map that stays open');
    final open = await seen(78, as: 'the map that stays open');
    final fresh = await seen(78, as: 'a new one');
    var other = 0;
    for (var i = 0; i < fresh.length; i += 4) {
      if ((fresh[i] - open[i]).abs() > 24) other++;
    }
    expect(other, lessThan(50));
  });

  testWidgets('a stone answers at once, and open country when no second tap follows', (
    tester,
  ) async {
    final heard = <String>[];
    await pumpPart(
      tester,
      SizedBox(
        height: 420,
        child: IndiaMap(
          drawIn: false,
          pins: const [MapPin(id: 'triund', lat: 32.26, lng: 76.35, color: Color(0xFF2E9160))],
          onPin: (pin) => heard.add(pin.id),
          onState: heard.add,
        ),
      ),
    );
    await letSettle(tester, 2);
    final map = tester.getRect(find.byType(IndiaMap));
    await tester.tapAt(map.center);
    await tester.pump();
    expect(heard, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    expect(heard, hasLength(1));
    heard.clear();
    // The stone stands a little above its point, in the far north.
    for (var y = map.top; y < map.center.dy && heard.isEmpty; y += 12) {
      for (var x = map.left + map.width * .2; x < map.right && heard.isEmpty; x += 20) {
        await tester.tapAt(Offset(x, y));
        await tester.pump();
        heard.removeWhere((name) => name != 'triund');
      }
    }
    expect(heard, ['triund']);
  });
}
