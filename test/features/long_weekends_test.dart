import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/catalog/holidays_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/long_weekends.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/discover/day_stones.dart';
import 'package:trekperience/features/discover/home_sections.dart';
import 'package:trekperience/features/discover/long_weekend.dart';
import 'package:trekperience/features/discover/long_weekends_screen.dart';
import 'package:trekperience/features/discover/outings.dart';
import 'package:trekperience/features/discover/trek_status.dart';

import '../support/app.dart';

List<Break> _breaks(int leave) => longWeekends(
  today: DateTime(2027, 1, 9),
  holidays: holidaysFrom(DateTime(2027, 1, 9)),
  leave: leave,
);

Break _free(String holiday, int leave) =>
    _breaks(leave).firstWhere((free) => free.holidays.any((off) => off.holiday.name == holiday));

void main() {
  group('what fits into a long weekend', () {
    List<OpenDate> none(Trek trek) => const [];

    test('is in season, short enough and not closed', () {
      for (var leave = 0; leave <= 3; leave++) {
        for (final free in _breaks(leave)) {
          for (final (:trek, date: _) in outingsIn(free, catalogTreks, none)) {
            expect(trek.days, lessThanOrEqualTo(free.length), reason: trek.name);
            expect(trek.isInSeason(free.from.month), isTrue, reason: trek.name);
            expect(trek.isInSeason(free.to.month), isTrue, reason: trek.name);
            expect(trek.isClosed, isFalse, reason: trek.name);
          }
        }
      }
    });

    test('puts a group of those days first and a restricted trek last', () {
      final free = _free('Republic Day', 1);
      final gokarna = catalogTreks.firstWhere((trek) => trek.id == 'gokarna-coast');
      final batch = Batch(
        id: 'ba',
        trekId: gokarna.id,
        organiserId: 'o',
        start: DateTime(2027, 1, 24),
        days: 1,
        capacity: 10,
        priceInr: 1000,
        meetingPoint: '',
        reportAt: '06:00',
      );
      final found = outingsIn(
        free,
        catalogTreks,
        (trek) => trek.id == gokarna.id ? [(batch: batch, seats: 4)] : const [],
      );
      expect(found.first.trek.id, 'gokarna-coast');
      expect(found.first.date?.batch.id, 'ba');
      // Two days leave two for the road, which beats one day.
      expect(found[1].trek.days, 2);
      expect(found.last.trek.access, Access.restricted);
    });

    test('leaves out a group that is not back in time', () {
      final free = _free('Republic Day', 1);
      final late = Batch(
        id: 'late',
        trekId: 'rajmachi',
        organiserId: 'o',
        start: DateTime(2027, 1, 26),
        days: 2,
        capacity: 10,
        priceInr: 1000,
        meetingPoint: '',
        reportAt: '06:00',
      );
      final found = outingsIn(free, catalogTreks, (_) => [(batch: late, seats: 4)]);
      expect(found.firstWhere((outing) => outing.trek.id == 'rajmachi').date, isNull);
    });

    test('danger of avalanches comes last, and is not what one more day is for', () {
      final free = _free('Holi', 3);
      final found = outingsIn(free, catalogTreks, (trek) => const []);
      final brahmatal = found.indexWhere((outing) => outing.trek.id == 'brahmatal');
      expect(brahmatal, greaterThan(0));
      expect(warningOf(found[brahmatal].trek, free)?.text, 'Avalanche danger');
      expect(
        found.skip(brahmatal).map((outing) => warningOf(outing.trek, free)),
        everyElement(isNotNull),
      );
      final shorter = _free('Republic Day', 1);
      expect(
        oneDayShortOf(shorter, catalogTreks).map((trek) => trek.id),
        isNot(contains('brahmatal')),
      );
    });

    test('says what is left for the road', () {
      final free = _free('Republic Day', 1);
      Trek days(int n) => catalogTreks.firstWhere((trek) => trek.days == n);
      expect(useOf(free, days(1)), '1 day, 3 left for the road');
      expect(useOf(free, days(2)), '2 days, 2 left for the road');
      expect(useOf(free, days(4)), '4 days, none left for the road');
    });

    test('knows what one more day would open', () {
      final april = _free('Ram Navami', 1);
      expect(april.length, 5);
      expect([
        for (final trek in oneDayShortOf(april, catalogTreks)) trek.id,
      ], contains('har-ki-dun'));
    });
  });

  test('the leave to ask for reads like a sentence', () {
    expect(leaveLine(_free('Good Friday', 0)), 'No leave needed.');
    expect(leaveLine(_free('Republic Day', 1)), 'Take Monday 25 January off.');
    expect(leaveLine(_free('Holi', 3)), 'Take 22, 24 and 25 March off.');
  });

  group('the page', () {
    Future<void> reach(WidgetTester tester, Finder finder) async {
      await tester.dragUntilVisible(
        finder,
        find.byType(Scrollable).first,
        const Offset(0, -240),
        maxIteration: 80,
      );
      await letSettle(tester);
    }

    testWidgets('grows with every day of leave', (tester) async {
      final world = await pumpScreen(tester, const LongWeekendsScreen());
      expect(find.text('Republic Day'), findsOne);
      expect(find.text('Take Monday 25 January off.'), findsOne);

      await tester.tap(find.text('None'));
      await letSettle(tester);
      expect(find.text('Republic Day'), findsNothing);
      expect(find.text('Good Friday'), findsOne);

      await tester.tap(find.text('3 days'));
      await letSettle(tester);
      expect(find.text('Republic Day'), findsOne);
      await reach(tester, find.text('Holi and Good Friday'));
      expect(find.text('Good Friday'), findsNothing);
      expect(world.read(longWeekendsProvider(3)).map((free) => free.length), contains(9));
    });

    testWidgets('lets the same stones stand while their days change', (tester) async {
      await pumpScreen(tester, const LongWeekendsScreen());
      final before = tester.state(find.byType(DayStones).first);
      expect(tester.widget<DayStones>(find.byType(DayStones).first).free.length, 4);
      await tester.tap(find.text('I work on Saturdays'));
      await letSettle(tester);
      expect(tester.widget<DayStones>(find.byType(DayStones).first).free.length, 3);
      expect(tester.state(find.byType(DayStones).first), same(before));
    });

    testWidgets('survives a hurried thumb', (tester) async {
      await pumpScreen(tester, const LongWeekendsScreen());
      for (final choice in ['3 days', 'None', '2 days', '1 day', '3 days', 'None', '1 day']) {
        await tester.tap(find.text(choice));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await letSettle(tester);
      expect(find.text('Republic Day'), findsOne);
      expect(tester.takeException(), isNull);
    });

    testWidgets('remembers who works on Saturdays', (tester) async {
      final world = await pumpScreen(tester, const LongWeekendsScreen());
      await tester.tap(find.text('I work on Saturdays'));
      await letSettle(tester);
      expect(world.read(settingsProvider).worksSaturdays, isTrue);
      // 24 to 26 January, still three days for one.
      expect(find.text('Sun, 24 Jan to Tue, 26 Jan'), findsOne);

      await tester.tap(find.text('None'));
      await letSettle(tester);
      expect(find.text('None without leave'), findsOne);
      await tester.tap(find.text('I work on Saturdays'));
      await letSettle(tester);
      expect(find.text('None without leave'), findsNothing);
      expect(find.text('Good Friday'), findsOne);
    });

    testWidgets('opens a trek', (tester) async {
      await pumpScreen(tester, const LongWeekendsScreen());
      await reach(tester, find.text('Kalsubai').first);
      await tester.tap(find.text('Kalsubai').first);
      await letSettle(tester);
      expect(pushed, [Routes.trek('kalsubai')]);
    });

    testWidgets('has every stone at its place where nothing may move', (tester) async {
      await pumpScreen(tester, const LongWeekendsScreen(), still: true);
      await tester.tap(find.text('None'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Republic Day'), findsNothing);
      final at = tester.getTopLeft(find.text('Good Friday'));
      await letSettle(tester);
      expect(tester.getTopLeft(find.text('Good Friday')), at);
    });

    testWidgets('says every day aloud', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, const LongWeekendsScreen());
      await reach(tester, find.byType(DayStones).first);
      expect(
        find.semantics.byLabel(
          'Sat, 23 Jan, weekend. Sun, 24 Jan, weekend. Mon, 25 Jan, leave. '
          'Tue, 26 Jan, Republic Day',
        ),
        findsOne,
      );
      expect(
        tester.getSemantics(find.text('Republic Day')),
        isSemantics(label: 'Republic Day', isHeader: true),
      );
      handle.dispose();
    });
  });

  testWidgets('home names the next one and opens the page', (tester) async {
    await pumpScreen(tester, const _Row());
    expect(find.text('Next long weekend'), findsOne);
    expect(find.text('Republic Day, 23–26 Jan. 4 days off for 1 day of leave'), findsOne);
    await tester.tap(find.text('Next long weekend'));
    await letSettle(tester);
    expect(pushed, [Routes.longWeekends]);
  });
}

class _Row extends StatelessWidget {
  const _Row();

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.fromLTRB(20, 80, 20, 0), child: WeekendRow());
}
