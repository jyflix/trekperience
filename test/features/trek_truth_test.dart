import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/common/access_look.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/reviews.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/trail_reports.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/discover/home_screen.dart';
import 'package:trekperience/features/trek/dock_plan.dart';
import 'package:trekperience/features/trek/sun_scene.dart';
import 'package:trekperience/features/trek/trek_detail_screen.dart';
import 'package:trekperience/features/trek/weather_screen.dart';

import '../support/app.dart';
import '../support/reading.dart';

const _member = 'u-ananya', _leader = 'u-stanzin';

Finder get _page =>
    find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;

Future<void> _reach(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 240, scrollable: _page, maxScrolls: 80);
  await letSettle(tester, 1);
  await Scrollable.ensureVisible(tester.element(target.first), alignment: .5);
  await letSettle(tester, 1);
}

void main() {
  setUpAll(loadFonts);

  group('what the demo made up says so', () {
    testWidgets('a trail report, and no leader vouches for it', (tester) async {
      final world = await pumpScreen(tester, const SizedBox(), as: _member);
      for (final report in world.read(trailReportsProvider).take(3)) {
        await pumpScreen(tester, TrekDetailScreen(trekId: report.trekId), as: _member);
        await _reach(tester, find.text(report.text));
        expect(find.text('Sample report'), findsWidgets);
        expect(find.text('Confirmed by a leader'), findsNothing);
      }
    });

    testWidgets('and one written here does not', (tester) async {
      final page = await pumpScreen(
        tester,
        const TrekDetailScreen(trekId: 'guru-shikhar'),
        as: _leader,
      );
      for (final report in page.read(trailReportsForProvider('guru-shikhar'))) {
        page.read(trailReportsProvider.notifier).confirm(report.id);
      }
      final samples = page.read(trailReportsForProvider('guru-shikhar')).length;
      page
          .read(trailReportsProvider.notifier)
          .add(trekId: 'guru-shikhar', condition: TrailCondition.mud, text: 'Wet to the temple.');
      await _reach(tester, find.text('Wet to the temple.'));
      expect(find.text('Confirmed by a leader'), findsOneWidget);
      expect(find.text('Sample report'), findsNWidgets(samples));
    });

    testWidgets('on Home', (tester) async {
      await pumpScreen(tester, const HomeScreen(), as: _member, tab: Routes.home);
      await _reach(tester, find.text('Fresh from the trail'));
      expect(find.textContaining('sample report'), findsWidgets);
      expect(find.textContaining('checked by a leader'), findsNothing);
      expect(find.byIcon(Icons.verified_rounded), findsNothing);
    });

    testWidgets('stars, and a real one among them is told apart', (tester) async {
      const id = 'guru-shikhar';
      final page = await pumpScreen(tester, const TrekDetailScreen(trekId: id), as: _member);
      final samples = page.read(reviewsForProvider(id)).length;
      await _reach(tester, find.text('of 5, from $samples sample reviews'));
      page.read(reviewsProvider.notifier).add(trekId: id, rating: 1, text: 'Too many cars.');
      await letSettle(tester, 1);
      expect(
        find.text('of 5, from ${samples + 1} reviews, $samples of them samples'),
        findsOneWidget,
      );
    });
  });

  testWidgets('the time beside the sun can be read at every hour', (tester) async {
    for (final minutes in [0, 340, 360, 420, 720, 1070, 1085, 1100, 1120, 1140, 1380]) {
      final now = DateTime(2027, 1, 9, minutes ~/ 60, minutes % 60);
      await pumpScreen(
        tester,
        const TrekDetailScreen(trekId: 'guru-shikhar'),
        now: now,
        still: true,
      );
      final ring = find.descendant(of: find.byType(SunScene), matching: find.byType(CustomPaint));
      expect(
        ring.evaluate().where((paint) {
          final pattern = paints
            ..something((method, arguments) {
              if (method != #drawCircle) return false;
              final pen = arguments[2] as Paint;
              return pen.style == PaintingStyle.stroke && pen.color.a > .7;
            });
          return (pattern as Matcher).matches(paint.renderObject, {});
        }),
        hasLength(1),
        reason: '$now',
      );
    }
  });

  testWidgets('somebody with a seat keeps the way to the pass, whatever becomes of the trek', (
    tester,
  ) async {
    final world = await pumpScreen(tester, const SizedBox(), as: _member);
    final trip = world.read(nextTripProvider)!;
    for (final trek in [
      trip.trek.copyWith(status: TrekStatus.paused),
      trip.trek.copyWith(access: Access.closed),
      trip.trek.copyWith(access: Access.restricted),
    ]) {
      final plan = DockPlan.of(
        trek: trek,
        me: null,
        manages: false,
        bookingOpen: true,
        onSale: const [],
        month: 1,
        mine: trip.batch,
      );
      expect(plan.action, DockAction.openPass);
      expect(plan.warning, isNotNull, reason: 'they are told what became of it');
    }
  });

  test('a trail that is open gets no green light', () {
    for (final trek in catalogTreks) {
      for (var month = 1; month <= 12; month++) {
        final look = accessLook(trek, month: month);
        expect(look.tone, isNot(Tone.good), reason: '${trek.id} in $month');
        expect(look.tone == Tone.danger, trek.isClosed, reason: trek.id);
      }
    }
  });

  test('nobody paints access by a table of their own', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (file.path.endsWith('common/access_look.dart')) continue;
      expect(
        file.readAsStringSync(),
        isNot(contains(RegExp(r'Access\.\w+[^;]{0,80}=> ?\(?(Tone|Icons)\.'))),
        reason: '${file.path} should ask accessLook',
      );
    }
  });

  testWidgets('with feet chosen, the text of a trek speaks of feet too', (tester) async {
    final page = await pumpScreen(tester, const TrekDetailScreen(trekId: 'brahmatal'));
    page.read(settingsProvider.notifier).change((s) => s.copyWith(feet: true));
    await letSettle(tester, 1);
    await _reach(tester, find.textContaining(asWritten('a broad snow slope to 12,250 ft')));
    expect(find.textContaining(RegExp(r'3,734\sm')), findsNothing);
  });

  testWidgets('the weather page says which trek it is about', (tester) async {
    await pumpScreen(tester, const WeatherScreen(trekId: 'goechala'), as: _member);
    expect(find.textContaining('Goechala').hitTestable(), findsWidgets);
    final verdict = tester.getRect(find.text('Better not'));
    expect(verdict.bottom, lessThan(844 / 2), reason: 'the answer comes first');
  });
}
