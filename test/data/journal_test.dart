import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/treks.dart';

import '../domain/sample.dart';
import 'phone.dart';

void main() {
  late Phone phone;
  setUp(() => phone = Phone());

  /// What is left of a trek of four days with a batch, for somebody who kept
  /// [logs] of it on the way. [logs] gets the trek and the first morning.
  ({String id, int xp}) comeHome(List<TrekLog> Function(Trek trek, String me, DateTime day) logs) {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
    final trek = phone.read(trekByIdProvider(batch.trekId))!;
    final me = phone.join('Zara Ansari');
    final booking = phone.book(batch);
    final xp = phone.user(me.id).xp;
    phone.now = phone.now.plusDays(1);
    for (final log in logs(trek, me.id, phone.now)) {
      log.viaLive
          ? phone.read(journalProvider.notifier).record(log)
          : phone
                .read(journalProvider.notifier)
                .add(trekId: trek.id, startedAt: log.startedAt, notes: log.notes);
    }
    phone
      ..as(leader.id)
      ..read(bookingsProvider.notifier).checkIn(booking.id, booking.people.first.id);
    phone.read(batchesProvider.notifier)
      ..setStatus(batch.id, BatchStatus.onTrail)
      ..setStatus(batch.id, BatchStatus.completed);
    phone.as(me.id);
    return (id: me.id, xp: phone.user(me.id).xp - xp);
  }

  TrekLog part(
    String id,
    Trek trek,
    String userId,
    DateTime day, {
    double km = .8,
    int up = 60,
    int high = 2080,
    bool finished = false,
  }) => walk(
    id,
    day,
    trek: trek,
    userId: userId,
    km: km,
    ascentM: up,
    maxAltitudeM: high,
    viaLive: true,
    finished: finished,
  );

  test('an hour recorded on the first day does not cost anybody the trek', () {
    final without = comeHome((_, _, _) => const []);
    final earned = Xp.forExpedition(phone.read(passportProvider).expeditions.single);
    expect(without.xp, earned);

    final short = comeHome((trek, me, day) => [part('lg-hour', trek, me, day)]);
    final passport = phone.read(passportProvider);
    expect(passport.stamps.single.times, 1);
    expect(passport.totals.nights, 3);
    expect(passport.totals.km, 20, reason: 'the hour is a part of it, not more');
    expect(short.xp, without.xp);
    expect(phone.read(myNoticesProvider).first.title, contains('in your passport'));
  });

  test('a trek recorded day by day earns what it earns in one piece', () {
    final without = comeHome((_, _, _) => const []);
    final daily = comeHome(
      (trek, me, day) => [
        part('lg-1', trek, me, day, km: 4, up: 400, high: 2400, finished: true),
        part('lg-2', trek, me, day.plusDays(1), km: 6, up: 600, high: 3000, finished: true),
        part('lg-3', trek, me, day.plusDays(2), km: 6, up: 500, high: 3200, finished: true),
        part('lg-4', trek, me, day.plusDays(3), km: 4, up: 0, high: 2700, finished: true),
      ],
    );
    final passport = phone.read(passportProvider);
    expect(phone.read(myLogsProvider), hasLength(4), reason: 'nothing is missing in them');
    expect(passport.stamps.single.times, 1);
    expect(passport.stamps.single.logId, 'lg-3');
    expect(passport.totals.nights, 3);
    expect(daily.xp, closeTo(without.xp, 1));
  });

  test('a trek written down before the batch was closed still earns its XP', () {
    final without = comeHome((_, _, _) => const []);
    final written = comeHome(
      (trek, me, day) => [walk('mine', day, trek: trek, notes: 'Cold hands')],
    );
    expect(written.xp, without.xp);
    expect(phone.read(myLogsProvider).single.notes, 'Cold hands');
    expect(phone.read(passportProvider).stamps.single.times, 1);
  });

  test('a batch does not overrule somebody who wrote that they turned back', () {
    final leader = phone.join('Bikram Rai', role: Role.leader);
    final batch = phone.openBatch(inDays: 1, leaderId: leader.id);
    final me = phone.join('Zara Ansari');
    final booking = phone.book(batch);
    final xp = phone.user(me.id).xp;
    phone.now = phone.now.plusDays(1);
    final mine = phone
        .read(journalProvider.notifier)
        .add(
          trekId: batch.trekId,
          startedAt: phone.now,
          distanceKm: 8,
          ascentM: 400,
          maxAltitudeM: 2400,
          finished: false,
        );
    phone
      ..as(leader.id)
      ..read(bookingsProvider.notifier).checkIn(booking.id, booking.people.first.id);
    phone.read(batchesProvider.notifier)
      ..setStatus(batch.id, BatchStatus.onTrail)
      ..setStatus(batch.id, BatchStatus.completed);
    phone.as(me.id);

    expect(phone.read(passportProvider).stamps, isEmpty);
    expect(phone.read(myLogsProvider).single.id, mine.id);
    expect(phone.read(myLogsProvider).single.finished, isFalse);
    expect(phone.user(me.id).xp - xp, 8 * 5 + 400 ~/ 20, reason: 'the app was there for that');
    final notice = phone.read(myNoticesProvider).first;
    expect(notice.route, contains(mine.id));
    expect(notice.title, isNot(contains('passport')));
  });

  test('a recording that stopped short of the top brings no XP for a trek', () {
    final me = phone.join('Zara Ansari');
    final trek = phone.listTrek();
    phone.as(me.id);
    final xp = phone.user(me.id).xp;
    phone
        .read(journalProvider.notifier)
        .record(part('lg', trek, me.id, phone.now, km: 4, up: 400, high: 2400, finished: true));
    expect(phone.user(me.id).xp - xp, 4 * 5 + 400 ~/ 20);
    expect(phone.read(passportProvider).stamps, isEmpty);
  });

  test('a log from before this was kept can still be read', () {
    final old = walk('old', DateTime(2026, 5, 1)).toJson()
      ..remove('startKm')
      ..remove('endedAt')
      ..remove('batchId');
    final log = TrekLog.fromJson(old);
    expect((log.startKm, log.endedAt, log.batchId), (0, null, null));
    final part = TrekLog(
      id: 'new',
      userId: 'u',
      trekId: 'ridge',
      startedAt: DateTime(2026, 5, 1, 7),
      duration: const Duration(hours: 2),
      distanceKm: 4,
      ascentM: 1,
      maxAltitudeM: 2,
      startKm: 4,
      endedAt: DateTime(2026, 5, 1, 15),
      batchId: 'b',
    );
    expect(TrekLog.fromJson(part.toJson()).toJson(), part.toJson());
  });
}
