import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/domain/sky/turn.dart';
import 'package:trekperience/features/sky/figure_painter.dart';
import 'package:trekperience/features/sky/night_strip.dart';
import 'package:trekperience/features/sky/sight_card.dart';
import 'package:trekperience/features/sky/sky_motion.dart';
import 'package:trekperience/features/sky/sky_screen.dart';

import '../support/app.dart';
import 'sky_hand.dart';

final evening = DateTime(2027, 1, 9, 19, 45);

SkyMotion motionOf(WidgetTester tester) =>
    tester.widget<NightStrip>(find.byType(NightStrip)).motion;

double azimuthOf(WidgetTester tester) => degrees(motionOf(tester).azimuth) % 360;

Finder button(String label) => find.bySemanticsLabel(label);

Future<void> choose(WidgetTester tester, String name) async {
  await tester.tap(button('What is up'));
  await letSettle(tester);
  final row = find.bySemanticsLabel(RegExp('^$name'));
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
}

void main() {
  setUpAll(loadFonts);

  for (final who in ['u-ishaan', 'u-ananya', 'u-stanzin', 'u-meera', 'u-kabir', null]) {
    testWidgets('opens for ${who ?? 'somebody signed out'}, over a camp', (tester) async {
      await pumpScreen(tester, const SkyScreen(), as: who);
      expect(find.textContaining('Night sky, '), findsOneWidget);
      expect(button('What is up'), findsOneWidget);
    });
  }

  testWidgets('a trek that is not there falls back quietly', (tester) async {
    await pumpScreen(tester, const SkyScreen(trekId: 'gone'));
    expect(find.textContaining('Night sky, '), findsOneWidget);
  });

  testWidgets('by day it opens tonight, when it is dark', (tester) async {
    await pumpScreen(tester, const SkyScreen());
    expect(find.text('Tonight'), findsOneWidget);
    final motion = motionOf(tester);
    expect(motion.sky.clock, motion.night.opening);
    expect(motion.sky.faintest, greaterThan(5));
  });

  testWidgets('at night it is now, and an idle sky asks for no frames', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening, still: true);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('7:45 pm'), findsOneWidget);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('drawing along the strip turns the sky, and Now brings it back', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    final motion = motionOf(tester);
    final before = motion.sky.stars;
    final strip = tester.getRect(find.byType(NightStrip));
    await tester.timedDragFrom(
      strip.centerLeft + const Offset(50, -8),
      const Offset(160, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pump(const Duration(milliseconds: 40));
    expect(motion.trail, isNot(0));
    await letSettle(tester, 4);
    expect(motion.trail, 0);
    expect(motion.sky.stars.a.angleTo(before.a), greaterThan(.5));
    // The pole does not move.
    expect(motion.sky.pole.azimuth.abs(), lessThan(.01));
    await tester.tap(button('Back to now'));
    await letSettle(tester);
    expect(motion.sky.clock.difference(evening).inSeconds.abs(), lessThan(2));
    expect(button('Back to now'), findsNothing);
  });

  testWidgets('a finger moves the sky and it runs on', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    final before = azimuthOf(tester);
    await tester.flingFrom(const Offset(200, 300), const Offset(-120, 0), 900);
    final released = azimuthOf(tester);
    expect(released, greaterThan(before + 10));
    await letSettle(tester);
    expect(azimuthOf(tester), greaterThan(released + 3));
  });

  testWidgets('without movement it stops where the finger stops', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening, still: true);
    await tester.flingFrom(const Offset(200, 300), const Offset(-120, 0), 900);
    final released = azimuthOf(tester);
    await letSettle(tester);
    expect(azimuthOf(tester), released);
  });

  testWidgets('a tap on a figure tells its story, a tap beside it ends it', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    final motion = motionOf(tester);
    await choose(tester, 'Mriga');
    await letSettle(tester);
    await tester.tap(button('Close'));
    await letSettle(tester);
    expect(find.byType(SightCard), findsNothing);
    expect(motion.picked, isNull);

    // Mriga is in the middle now.
    await tester.tapAt(const Offset(195, 344));
    await letSettle(tester);
    expect(find.textContaining('arrow that hit it'), findsOneWidget);
    expect(motion.drawn, 1);
  });

  testWidgets('a line in the list brings it to the middle, above its card', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    await choose(tester, 'Dhruva');
    await letSettle(tester);
    expect(motionOf(tester).azimuth.abs(), lessThan(.05));
    final size = tester.getSize(find.byType(SkyScreen));
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<FigurePainter>()
        .first;
    final star = painter.motion.view(size).project(painter.motion.sky.pole)!;
    expect(star.dx, closeTo(size.width / 2, 20));
    expect(star.dy, lessThan(tester.getTopLeft(find.byType(SightCard)).dy));
    expect(find.textContaining('not where the trail goes'), findsOneWidget);
  });

  testWidgets('something that is not up yet turns the night on to its hour', (tester) async {
    await pumpScreen(tester, const SkyScreen(), now: evening);
    await choose(tester, 'Guru');
    await letSettle(tester, 3);
    final motion = motionOf(tester);
    expect(motion.sky.clock.isAfter(evening.add(const Duration(minutes: 30))), isTrue);
    expect(find.textContaining('Jupiter. '), findsOneWidget);
    expect(find.textContaining('Below'), findsNothing);
    expect(button('Back to now'), findsOneWidget);
  });

  testWidgets('a screen reader can move the time', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const SkyScreen(), now: evening);
    final node = tester.getSemantics(find.bySemanticsLabel('Time of night'));
    expect(node.value, '7:45 pm');
    tester.semantics.increase(find.semantics.byLabel('Time of night'));
    await letSettle(tester);
    expect(find.text('8:15 pm'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('another place can be chosen', (tester) async {
    await pumpScreen(tester, const SkyScreen(trekId: 'brahmatal'), now: evening);
    await tester.tap(find.textContaining('Night sky, '));
    await letSettle(tester);
    await tester.tap(find.text('Kedarkantha').first);
    await letSettle(tester);
    expect(find.textContaining('Kedarkantha, '), findsOneWidget);
  });

  group('the phone', () {
    Future<void> point(WidgetTester tester) async {
      await tester.tap(button('Point the phone at the sky'));
      await tester.pump();
    }

    testWidgets('leads the sky, and the finger takes over again', (tester) async {
      await pumpScreen(tester, const SkyScreen(), now: evening);
      final hand = SkyHand();
      await point(tester);
      await hand.look(tester, 300, 30);
      expect(azimuthOf(tester), closeTo(300, 1));
      await hand.look(tester, 90, 20, beats: 250);
      expect(azimuthOf(tester), closeTo(90, 2));
      await tester.tap(button('Stop following the phone'));
      await letSettle(tester);
      expect(hand.listening, isEmpty);
      expect(azimuthOf(tester), closeTo(90, 2));
    });

    testWidgets('is told which way to turn for what was picked', (tester) async {
      await pumpScreen(tester, const SkyScreen(), now: evening);
      final hand = SkyHand();
      await point(tester);
      await hand.look(tester, 20, 30);
      await choose(tester, 'Mriga');
      await hand.look(tester, 20, 30);
      expect(find.textContaining('Turn right'), findsOneWidget);
      await hand.look(tester, 111, 43, beats: 250);
      expect(find.textContaining('Turn right'), findsNothing);
      await tester.tap(button('Stop following the phone'));
      await tester.pump();
    });

    testWidgets('rests its sensors under a sheet and in the background', (tester) async {
      await pumpScreen(tester, const SkyScreen(), now: evening);
      final hand = SkyHand();
      await point(tester);
      await hand.look(tester, 20, 30);
      expect(hand.listening, hasLength(3));
      await tester.tap(button('What is up'));
      await tester.pump();
      await tester.pump();
      expect(hand.listening, isEmpty);
      Navigator.of(tester.element(find.textContaining('without clouds'))).pop();
      await tester.pump();
      await tester.pump();
      expect(hand.listening, hasLength(3));
      await hand.look(tester, 20, 30);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(hand.listening, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(hand.listening, hasLength(3));
      await hand.look(tester, 20, 30);
      await tester.tap(button('Stop following the phone'));
      await tester.pump();
    });

    for (final (what, hand) in [
      ('without a compass', () => SkyHand(compass: false)),
      ('that stays silent', () => SkyHand(silent: true)),
    ]) {
      testWidgets('$what leaves the finger in charge and says so', (tester) async {
        await pumpScreen(tester, const SkyScreen(), now: evening);
        final phone = hand();
        await point(tester);
        await phone.look(tester, 20, 30, beats: 140);
        expect(find.textContaining('cannot tell where it points'), findsOneWidget);
        expect(button('Point the phone at the sky'), findsOneWidget);
        expect(phone.listening, isEmpty);
        await letSettle(tester, 6);
      });
    }

    testWidgets('near a magnet asks for a figure of eight', (tester) async {
      await pumpScreen(tester, const SkyScreen(), now: evening);
      final hand = SkyHand();
      await point(tester);
      await hand.look(tester, 20, 30, strength: 150);
      expect(find.textContaining('figure of eight'), findsOneWidget);
      await tester.tap(button('Stop following the phone'));
      await letSettle(tester);
      expect(find.textContaining('figure of eight'), findsNothing);
    });
  });

  testWidgets('holds on the smallest phone with the largest text', (tester) async {
    for (final dark in [false, true]) {
      await pumpScreen(
        tester,
        const SkyScreen(),
        now: evening,
        size: const Size(320, 640),
        textScale: 1.6,
        still: true,
        dark: dark,
      );
      await choose(tester, 'Mriga');
      await letSettle(tester);
      expect(find.byType(SightCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
