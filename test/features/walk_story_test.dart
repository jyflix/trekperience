import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/outside.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/core/theme/type.dart';
import 'package:trekperience/core/ui/snug_text.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/pass_picture.dart';
import 'package:trekperience/features/trail/flag_planting.dart';
import 'package:trekperience/features/trail/recap_card.dart';
import 'package:trekperience/features/trail/recap_screen.dart';
import 'package:trekperience/features/trail/recap_story.dart';
import 'package:trekperience/features/you/certificate_screen.dart';
import 'package:trekperience/features/you/journal_entry_screen.dart';
import 'package:trekperience/features/you/journal_screen.dart';
import 'package:trekperience/features/you/skyline.dart';
import 'package:trekperience/features/you/walk_line.dart';

import '../support/app.dart';
import '../support/reading.dart';

/// What a walk that was recorded turns into: its recap, its line, its place in
/// the journal. Most of it on Brahmatal, 24 km up to 3,734 m at 13.5 km.
final _brahmatal = catalogTreks.firstWhere((trek) => trek.id == 'brahmatal');

/// A recording of [km] that began [startKm] along the route, and followed it.
TrekLog _recording({
  String id = 'lg-part',
  double startKm = 0,
  required double km,
  int day = 1,
  bool finished = true,
  bool simulated = false,
}) {
  final trace = [
    for (var at = 0.0; at < km; at += .1)
      TrackPoint(
        km: at,
        altitudeM: _brahmatal.altitudeAt(startKm + at).round(),
        t: (at * 1800).round(),
      ),
  ];
  return TrekLog(
    id: id,
    userId: 'u-ananya',
    trekId: _brahmatal.id,
    startedAt: DateTime(2026, 2, day, 6, 30),
    duration: Duration(minutes: (km * 30).round()),
    distanceKm: km,
    ascentM: 400,
    maxAltitudeM: trace.map((point) => point.altitudeM).reduce((a, b) => a > b ? a : b),
    trace: trace,
    viaLive: true,
    simulated: simulated,
    finished: finished,
    startKm: startKm,
    endedAt: DateTime(2026, 2, day, 15),
  );
}

List<String> _names(WalkLine line) => [for (final point in line.points) ?point.name];

RecapStory _story(TrekLog log, [List<TrekLog> others = const []]) => RecapStory.of(
  log: log,
  trek: _brahmatal,
  treks: catalogTreks,
  passport: Passport.of('u-ananya', [log, ...others], catalogTreks),
);

double _lightAt(ByteData bytes, int at) => Color.fromARGB(
  255,
  bytes.getUint8(at),
  bytes.getUint8(at + 1),
  bytes.getUint8(at + 2),
).computeLuminance();

Future<ProviderContainer> _pump(WidgetTester tester, Widget page, List<TrekLog> logs) =>
    pumpScreen(tester, page, overrides: [myLogsProvider.overrideWithValue(logs)]);

void main() {
  setUpAll(loadFonts);

  final tilandi = _brahmatal.waypoints.firstWhere((place) => place.name.contains('Tilandi'));

  group('a walk that began on a later day', () {
    final log = _recording(startKm: tilandi.km, km: 2.7);
    final passed = [
      for (final place in _brahmatal.waypoints)
        if (place.km >= tilandi.km && place.km <= tilandi.km + 2.7) place.name,
    ];

    test('is told with the places it went past', () {
      final story = _story(log);
      expect(story.placeAt(0), tilandi.name);
      expect(story.placeAt(2.7), passed.last);
      expect(story.startPlace, tilandi.name);
    });

    test('has only those on its line, where they are', () {
      final line = WalkLine.of(log, _brahmatal);
      expect(_names(line), passed);
      for (final point in line.points) {
        if (point.name == null) continue;
        final place = _brahmatal.waypoints.firstWhere((place) => place.name == point.name);
        expect(point.altitudeM, closeTo(place.altitudeM, 40), reason: place.name);
      }
    });
  });

  test('a walk that turned round names no place twice, and none beyond', () {
    final out = _recording(km: 5, finished: false);
    final log = out.copyWith(
      distanceKm: 10,
      trace: [
        ...out.trace,
        for (final point in out.trace.reversed)
          TrackPoint(km: 9.9 - point.km, altitudeM: point.altitudeM, t: 20000),
      ],
    );
    final passed = [
      for (final place in _brahmatal.waypoints)
        if (place.km <= 5) place.name,
    ];
    expect(_names(WalkLine.of(log, _brahmatal)), passed);
    expect(_story(log).placeAt(9.9), passed.last);
  });

  test('a phone that measured short still names the end of the route', () {
    final all = _recording(km: 24);
    final log = all.copyWith(
      distanceKm: 22,
      trace: [
        for (final point in all.trace)
          TrackPoint(km: point.km * 22 / 24, altitudeM: point.altitudeM, t: point.t),
      ],
    );
    expect(_names(WalkLine.of(log, _brahmatal)).last, _brahmatal.waypoints.last.name);
  });

  test('the last camp is not the end, however near it is', () {
    for (final (id, camp) in const [('goechala', 38.0), ('sandakphu', 43.0)]) {
      final trek = catalogTreks.firstWhere((trek) => trek.id == id);
      final log = _recording(km: 1).copyWith(
        distanceKm: camp,
        maxAltitudeM: 4160,
        trace: [
          for (var km = 0.0; km <= camp; km += .1)
            TrackPoint(km: km, altitudeM: trek.altitudeAt(km).round(), t: (km * 1800).round()),
        ],
      );
      expect(WalkedWay(log, trek).placeAt(camp)!.km, lessThan(camp + .1), reason: id);
    }
  });

  test('the line of hills adds up to what the passport says', () {
    final logs = [
      _recording(id: 'a', km: 6, day: 1),
      _recording(id: 'b', startKm: 6, km: 8, day: 2),
      _recording(id: 'c', startKm: 14, km: 10, day: 3),
    ];
    final skyline = Skyline.of([for (final log in logs) (log: log, trek: _brahmatal)]);
    final totals = Passport.of('u-ananya', logs, catalogTreks).totals;
    final end = skyline.at(skyline.hills.last.to);
    expect((end.treks, end.km), (1, totals.km));
    expect((totals.treks, totals.km), (1, 24));
  });

  group('the recap', () {
    Future<void> goTo(WidgetTester tester, String words) async {
      for (var i = 0; i < 8 && find.text(words).evaluate().isEmpty; i++) {
        await tester.tapAt(const Offset(300, 600));
        await letSettle(tester, 1);
      }
      expect(find.text(words), findsOneWidget);
    }

    testWidgets('of a day on the way promises the stamp and does not claim it', (tester) async {
      final log = _recording(km: 6);
      await _pump(tester, RecapScreen(logId: log.id), [log]);
      await goTo(tester, 'This part is done');
      expect(find.text('You did it'), findsNothing);
      expect(find.textContaining('once you have walked to Brahmatal Top'), findsOneWidget);
    });

    testWidgets('of the day at the top strikes it', (tester) async {
      final camp = _brahmatal.waypoints.lastWhere((place) => place.km < 12);
      final logs = [_recording(id: 'top', startKm: camp.km, km: 4, day: 2), _recording(km: 6)];
      await _pump(tester, const RecapScreen(logId: 'top'), logs);
      expect(find.textContaining('You set out from ${camp.name} at 6:30'), findsOneWidget);
      await goTo(tester, 'You did it');
    });

    testWidgets('of a walk given up at once promises nothing', (tester) async {
      final log = _recording(km: .05, finished: false);
      await _pump(tester, RecapScreen(logId: log.id), [log]);
      await goTo(tester, 'And then you turned round');
      expect(find.textContaining('count in your passport'), findsNothing);
      expect(find.textContaining('nothing in it to count'), findsOneWidget);
    });

    testWidgets('names no trek that waits for approval', (tester) async {
      final app = await pumpScreen(tester, const SizedBox());
      final waiting = app.read(treksProvider).where((trek) => trek.status != TrekStatus.live);
      expect(waiting, isNotEmpty);
      final log = _recording(km: 24, simulated: true);
      await _pump(tester, RecapScreen(logId: log.id), [log]);
      for (var i = 0; i < 2; i++) {
        await tester.tapAt(const Offset(300, 600));
        await letSettle(tester, 1);
      }
      expect(find.text('The top of this walk'), findsOneWidget);
      expect(find.textContaining('Higher than '), findsOneWidget);
      for (final trek in waiting) {
        expect(find.textContaining(trek.name), findsNothing);
      }
    });

    testWidgets('of a simulated walk does not say when a button was tapped', (tester) async {
      final log = _recording(km: 24, simulated: true);
      final evening = TrekLog.fromJson({
        ...log.toJson(),
        'startedAt': DateTime(2026, 2, 1, 18, 41).toUtc().toIso8601String(),
      });
      expect(_story(evening).startHour, lessThan(8));
      await _pump(tester, RecapScreen(logId: evening.id), [evening]);
      expect(find.textContaining('A simulated walk'), findsOneWidget);
      expect(find.textContaining('You set out'), findsNothing);
    });
  });

  testWidgets('a picture of a walk or a pass is as sharp from a coarse screen', (tester) async {
    for (final picture in [
      WalkCard(story: _story(_recording(km: 12))),
      Consumer(builder: (_, ref, _) => PassPicture(ref.watch(myTripsProvider).first)),
    ]) {
      await pumpScreen(tester, OverflowBox(maxWidth: 900, child: picture), textScale: 2);
      final land = tester.element(find.byType(Diorama));
      expect(View.of(land).devicePixelRatio, lessThan(AsPicture.ratio));
      expect(MediaQuery.devicePixelRatioOf(land), AsPicture.ratio);
      expect(MediaQuery.textScalerOf(land), TextScaler.noScaling);
    }
  });

  group('the words of the recap', () {
    /// How light it is behind the words in [rect], the words themselves left out.
    Future<double> behind(WidgetTester tester, Rect rect) async {
      late double middle;
      await tester.runAsync(() async {
        final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
        final image = await layer.toImage(Offset.zero & tester.view.physicalSize, pixelRatio: .5);
        final bytes = (await image.toByteData())!;
        final lights = <double>[
          for (var y = rect.top.ceil(); y < rect.bottom; y++)
            for (var x = rect.left.ceil(); x < rect.right; x++)
              _lightAt(bytes, ((y * image.width + x) * 4).toInt()),
        ]..removeWhere((light) => light > .93);
        image.dispose();
        lights.sort();
        middle = lights[lights.length ~/ 2];
      });
      return middle;
    }

    for (final hour in const [6, 13]) {
      testWidgets('can be read over a white summit at $hour', (tester) async {
        final log = TrekLog.fromJson({
          ..._recording(km: 24).toJson(),
          'startedAt': DateTime(2026, 12, 1, hour).toUtc().toIso8601String(),
          'spotted': [
            'Oak',
            'Deodar',
            'Rhododendron',
            'Maple',
            'Himalayan monal',
            'Koklass pheasant',
          ],
        });
        await pumpScreen(
          tester,
          RecapScreen(logId: log.id),
          still: true,
          overrides: [
            myLogsProvider.overrideWithValue([log]),
          ],
        );
        // White needs 4.5 to 1, so what is behind it may be .18 at most.
        expect(
          await behind(tester, tester.getRect(find.textContaining('You set out'))),
          lessThan(.19),
        );
        while (find.text('Koklass pheasant').evaluate().isEmpty) {
          await tester.tapAt(const Offset(300, 600));
          await letSettle(tester, 1);
        }
        for (final seen in const ['Oak', 'Rhododendron', 'Koklass pheasant']) {
          expect(
            await behind(tester, tester.getRect(find.text(seen))),
            lessThan(.19),
            reason: seen,
          );
        }
      });
    }

    test('are never split on the ladder of treks', () {
      for (final trek in catalogTreks) {
        for (final page in const [320.0, 390.0]) {
          // Four peaks side by side, as HeightMoment sets them.
          final room = (page - 40) / 4 - 6;
          final style = SnugText.styleFor(trek.name, Type.caption, room: room, lines: 2);
          expect(style.fontSize, greaterThanOrEqualTo(9), reason: '${trek.name} on $page');
          for (final word in trek.name.split(' ')) {
            final painter = TextPainter(
              text: TextSpan(text: word, style: style),
              textDirection: TextDirection.ltr,
            )..layout();
            expect(painter.width, lessThanOrEqualTo(room), reason: '$word on $page');
            painter.dispose();
          }
        }
      }
    });
  });

  testWidgets('the words under the flag stand clear of the tabs, however large', (tester) async {
    await pumpScreen(
      tester,
      FlagPlanting(
        trek: _brahmatal,
        walk: const LiveTrek(),
        log: _recording(km: 24, finished: false),
        onDone: () {},
      ),
      size: const Size(320, 640),
      textScale: 2,
      tab: Routes.trail,
    );
    final words = find.textContaining('Turning back is part of it');
    final tabs = MediaQuery.paddingOf(tester.element(words)).bottom;
    expect(tabs, greaterThan(40));
    expect(tester.getRect(words).bottom, lessThanOrEqualTo(640 - tabs));
    expect(tester.getSize(words).width, greaterThan(200), reason: 'and can still be read');
  });

  group('a trek recorded in parts', () {
    final parts = [
      _recording(id: 'day-3', startKm: 14, km: 10, day: 3),
      _recording(id: 'day-2', startKm: 6, km: 8, day: 2),
      _recording(id: 'day-1', km: 6, day: 1),
    ];

    testWidgets('has one certificate for all of it', (tester) async {
      await _pump(tester, const CertificateScreen(logId: 'day-1'), parts);
      expect(
        find.bySemanticsLabel(RegExp(asWritten('24 km on foot, starting on 1 Feb 2026'))),
        findsOneWidget,
      );
      await _pump(tester, const CertificateScreen(logId: 'day-1'), [parts.last]);
      expect(find.textContaining('The certificate comes once'), findsOneWidget);
    });

    testWidgets('has one stamp in the journal', (tester) async {
      await _pump(tester, const JournalScreen(), parts);
      expect(find.textContaining('A part of the trek'), findsNWidgets(2));
      await _pump(tester, const JournalEntryScreen(logId: 'day-1'), [parts.last]);
      expect(find.textContaining('A part of the trek'), findsOneWidget);
      expect(find.text('Certificate'), findsNothing);
    });

    testWidgets('is not what the whole trek from the batch says it is', (tester) async {
      final top = _recording(id: 'top', startKm: 6, km: 8, day: 2);
      final batch = TrekLog(
        id: 'batch',
        userId: 'u-ananya',
        trekId: _brahmatal.id,
        startedAt: DateTime(2026, 2, 1, 7),
        duration: _brahmatal.hoursOnFoot,
        distanceKm: _brahmatal.distanceKm,
        ascentM: _brahmatal.ascentM,
        maxAltitudeM: _brahmatal.high.altitudeM,
        batchId: 'b',
      );
      await _pump(tester, const JournalScreen(), [top, batch]);
      expect(find.textContaining('A part of the trek'), findsNothing);
      await _pump(tester, const JournalScreen(), [_recording(km: .05)]);
      expect(find.textContaining('A part of the trek'), findsNothing);
      expect(find.textContaining('Over before the first steps'), findsOneWidget);
    });
  });
}
