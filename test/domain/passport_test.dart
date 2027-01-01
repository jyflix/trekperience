import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import 'sample.dart';

void main() {
  final fort = ridge.copyWith(
    id: 'fort',
    region: TrekRegion.sahyadri,
    days: 1,
    waypoints: const [
      Waypoint(name: 'Village', km: 0, altitudeM: 300, kind: WaypointKind.village),
      Waypoint(name: 'Fort', km: 4, altitudeM: 1100, kind: WaypointKind.fort),
    ],
  );
  Passport passport(List<TrekLog> logs) => Passport.of('u-test', logs, [ridge, fort]);
  Milestone milestone(Passport passport, String id) =>
      passport.milestones.firstWhere((milestone) => milestone.id == id);

  test('is empty but complete for someone who has walked nothing', () {
    final empty = passport(const []);
    expect(empty.stamps, isEmpty);
    expect(empty.totals.treks, 0);
    expect(empty.milestones.length, inInclusiveRange(16, 20));
    expect(empty.milestones.map((milestone) => milestone.id).toSet(), hasLength(19));
    expect(empty.milestones.every((m) => !m.unlocked && m.progress == 0), isTrue);
  });

  test('stamps each trek once, with the first date', () {
    final result = passport([
      walk('b', DateTime(2026, 5, 9)),
      walk('a', DateTime(2025, 10, 2)),
      walk('c', DateTime(2026, 1, 4), trek: fort, maxAltitudeM: 1100, km: 8),
    ]);
    expect(result.stamps.map((stamp) => stamp.trekId), ['fort', 'ridge']);
    expect(result.stamps.last.date, DateTime(2025, 10, 2));
    expect(result.stamps.last.logId, 'a');
    expect(result.stamps.last.times, 2);
    expect(result.totals.treks, 3);
    expect(result.totals.nights, 6);
    expect(result.totals.km, 48);
    expect(result.totals.regions, {TrekRegion.garhwal, TrekRegion.sahyadri});
  });

  test('counts only the walks of that person', () {
    expect(passport([walk('x', DateTime(2026), userId: 'u-other')]).totals.treks, 0);
  });

  test('a simulated walk counts for nothing', () {
    final played = walk('sofa', DateTime(2026, 7, 1), simulated: true, spotted: {'monal'});
    final result = passport([played]);
    expect(result.stamps, isEmpty);
    expect(result.totals.treks, 0);
    expect(result.totals.km, 0);
    expect(result.totals.highestM, 0);
    expect(result.milestones.every((m) => !m.unlocked && m.progress == 0), isTrue);
    expect(result.expeditions, isEmpty, reason: 'and so it earns no XP');
    expect(TrekLog.fromJson(played.toJson()).simulated, isTrue);
  });

  test('turning back earns the height and the distance but no stamp', () {
    final result = passport([
      walk('a', DateTime(2026, 7, 1), finished: false, km: 30, maxAltitudeM: 3050),
    ]);
    expect(result.stamps, isEmpty);
    expect(milestone(result, 'alt-3000').unlocked, isTrue);
    expect(milestone(result, 'km-25').unlocked, isTrue);
    expect(milestone(result, 'first-night').unlocked, isFalse);
    expect(milestone(result, 'monsoon-walker').unlocked, isFalse);
  });

  test('a low saddle is no mountain pass', () {
    Passport crossing(int altitudeM) {
      final trek = ridge.copyWith(
        waypoints: [
          ...ridge.waypoints,
          Waypoint(name: 'Saddle', km: 14, altitudeM: altitudeM, kind: WaypointKind.pass),
        ],
      );
      return Passport.of('u-test', [walk('a', DateTime(2026, 5))], [trek]);
    }

    expect(milestone(crossing(685), 'over-the-pass').unlocked, isFalse);
    expect(milestone(crossing(3660), 'over-the-pass').unlocked, isTrue);
  });

  test('unlocks on the day of the walk that got there', () {
    final result = passport([
      walk('b', DateTime(2026, 5, 9)),
      walk('a', DateTime(2026, 4, 1), km: 20),
      walk('c', DateTime(2026, 7, 20), trek: fort, km: 20, maxAltitudeM: 1100),
    ]);
    expect(milestone(result, 'alt-3000').unlockedAt, DateTime(2026, 4, 1));
    expect(milestone(result, 'km-25').unlockedAt, DateTime(2026, 5, 9));
    expect(milestone(result, 'km-50').unlockedAt, DateTime(2026, 7, 20));
    expect(milestone(result, 'km-100').progress, closeTo(.6, .001));
    expect(milestone(result, 'monsoon-walker').unlockedAt, DateTime(2026, 7, 20));
    expect(milestone(result, 'fort-keeper').progress, closeTo(1 / 3, .001));
    expect(milestone(result, 'alt-4000').progress, closeTo(.8, .001));
  });

  test('gives every rutu its due', () {
    final result = passport([
      for (final month in [1, 3, 5, 7, 9, 11]) walk('m$month', DateTime(2026, month, 10)),
    ]);
    expect(milestone(result, 'six-ritus').unlockedAt, DateTime(2026, 11, 10));
  });

  group('a trek recorded day by day', () {
    TrekLog day(String id, int date, double km, int high, {bool finished = true}) => walk(
      id,
      DateTime(2026, 5, date, 7),
      km: km,
      ascentM: 400,
      maxAltitudeM: high,
      viaLive: true,
      finished: finished,
    );

    test('is one trek, one stamp and the nights between its days', () {
      final result = passport([
        day('one', 1, 4, 2400),
        day('two', 2, 6, 3000),
        day('three', 3, 6, 3190),
      ]);
      expect(result.stamps.single.times, 1);
      expect(result.stamps.single.logId, 'three', reason: 'the day they stood at the top');
      expect(result.stamps.single.date, DateTime(2026, 5, 3, 7));
      expect(result.totals.treks, 1);
      expect(result.totals.nights, 2);
      expect(result.totals.km, 16);
      expect(milestone(result, 'ten-nights').unlocked, isFalse);
    });

    test('leaves no stamp before the top, but counts what was walked', () {
      final result = passport([day('one', 1, 4, 2400), day('two', 2, 6, 3000)]);
      expect(result.stamps, isEmpty);
      expect(result.totals.treks, 0);
      expect(result.totals.km, 10);
      expect(result.totals.nights, 1);
    });

    test('starts again once those days are over', () {
      final result = passport([day('may', 1, 20, 3200), day('later', 20, 20, 3200)]);
      expect(result.stamps.single.times, 2);
      expect(result.totals.nights, 6, reason: 'each of the two holds the whole trek');
    });

    test('ended before the first step is no trek', () {
      final result = passport([day('nothing', 1, 0, 3200)]);
      expect(result.stamps, isEmpty);
      expect(result.totals.nights, 0);
      expect(result.totals.highestM, 0);
    });

    test('is not added to the whole of it, written down as well', () {
      final result = passport([day('one', 1, 4, 2400), walk('all', DateTime(2026, 5, 1, 9))]);
      expect(result.stamps.single.times, 1);
      expect(result.totals.km, 20);
      expect(result.totals.nights, 3);
    });
  });

  test('levels start where they say and end at the summit', () {
    expect(Level.fromXp(0).name, 'Trailhead');
    expect(Level.fromXp(-50).xp, 0);
    expect(Level.fromXp(99).name, 'Trailhead');
    expect(Level.fromXp(100).name, 'Forest line');
    expect(Level.fromXp(200).progress, closeTo(.5, .001));
    final top = Level.fromXp(99999);
    expect((top.name, top.index, top.next, top.progress), ('Summit', 6, null, 1.0));
    for (var xp = 0; xp < 5000; xp += 13) {
      expect(Level.fromXp(xp).progress, inInclusiveRange(0, 1));
    }
  });
}
