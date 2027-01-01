import '../../domain/domain.dart';
import 'batches.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';

/// Where Ananya and Stanzin have been. Newest first.
List<TrekLog> seedLogs(
  Moments when,
  SeedBatches batches,
  List<Booking> bookings,
  List<Trek> treks,
) {
  final byId = {for (final trek in treks) trek.id: trek};
  return [
    ..._ananyas(when, batches, bookings, byId),
    for (final batch in batches.past)
      if (batch.leaderId == DemoAccounts.leader)
        _log(
          byId[batch.trekId]!,
          id: 'lg-stanzin-${batch.id}',
          userId: DemoAccounts.leader,
          startedAt: batch.start.add(const Duration(hours: 7)),
        ),
  ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
}

/// What Ananya did before this season, and what she wrote about it. The first
/// three that are in the catalogue count.
const _earlier = {
  'harishchandragad':
      'Sat at Konkan Kada until the sun was gone and nobody wanted to be the '
      'first to stand up. Pithla bhakri near the temple after.',
  'rajmachi': 'Easy walk, bad shoes. Came home with one blister for each fort.',
  'valley-of-flowers':
      'Turned back on the climb to Hemkund when the rain would not let up. The '
      'valley the day before was enough.',
  'hampta-pass':
      'Green on one side of the pass, bare rock on the other, as if somebody '
      'had changed the channel.',
  'kedarkantha':
      'Left camp at three, reached the top at six. Tejas cried. I am writing '
      'this down so that he cannot deny it.',
  'dayara-bugyal': 'Grass in every direction for a whole day. I have never slept so well.',
};

const _thisSeason = [
  'Tejas carried the chivda and ate most of it before the first camp. The last '
      'climb was quiet, everyone just breathing.',
  'Went with the batch alone and came back with six new numbers in my phone. '
      'Somebody was singing in the next tent until ten.',
];

List<TrekLog> _ananyas(
  Moments when,
  SeedBatches batches,
  List<Booking> bookings,
  Map<String, Trek> treks,
) {
  final logs = <TrekLog>[];
  void add(Trek trek, DateTime day, String notes, {bool viaLive = false, bool finished = true}) {
    final id = 'lg-ananya-${logs.length + 1}';
    final dice = Dice(id);
    logs.add(
      _log(
        trek,
        id: id,
        userId: DemoAccounts.member,
        startedAt: day.add(Duration(hours: 6, minutes: dice.between(5, 55))),
        viaLive: viaLive,
        finished: finished,
        notes: notes,
        spotted: dice.some([
          for (final name in [...trek.flora, ...trek.fauna])
            if (!_rarities.hasMatch(name)) name,
        ], 3).toSet(),
      ),
    );
  }

  // The ones she walked with a batch, the latest recorded live.
  final starts = {for (final batch in batches.past) batch.id: batch.start};
  for (final booking in bookings) {
    final start = starts[booking.batchId];
    if (booking.userId != DemoAccounts.member || start == null) continue;
    add(
      treks[booking.trekId]!,
      start,
      _thisSeason[logs.length % _thisSeason.length],
      viaLive: logs.isEmpty,
    );
  }

  // Not anywhere she has booked since, or the app would greet her with a trek
  // she knows already.
  final booked = {
    for (final booking in bookings)
      if (booking.userId == DemoAccounts.member) booking.trekId,
  };
  final earlier = [
    for (final MapEntry(key: id, value: notes) in _earlier.entries)
      if (treks[id] case final trek? when !booked.contains(id)) (trek, notes),
  ].take(3);
  var latest = when.today.plusDays(-215);
  for (final (index, (trek, notes)) in earlier.indexed) {
    final day = trek.goodDayBefore(latest, Dice('went to ${trek.id}'));
    add(
      trek,
      day,
      notes,
      viaLive: index == 0,
      // People turn back, and the journal should show that it is fine.
      finished: !notes.startsWith('Turned back'),
    );
    latest = day.plusDays(-120);
  }
  return logs;
}

TrekLog _log(
  Trek trek, {
  required String id,
  required String userId,
  required DateTime startedAt,
  bool viaLive = false,
  bool finished = true,
  String notes = '',
  Set<String> spotted = const {},
}) {
  final share = finished ? 1.0 : .6;
  final km = trek.routeKm * share;
  final told = trek.hoursOnFoot;
  final onFoot =
      (told > Duration.zero ? told : Duration(minutes: (trek.distanceKm * 24).round())) * share;
  final heights = _heights(trek, km);
  return TrekLog(
    id: id,
    userId: userId,
    trekId: trek.id,
    startedAt: startedAt,
    duration: onFoot,
    distanceKm: (trek.distanceKm * share * 10).round() / 10,
    ascentM: _climbed(heights).round(),
    maxAltitudeM: heights.reduce((a, b) => a > b ? a : b).round(),
    trace: viaLive ? _trace(trek, km, onFoot, Dice('trace $id')) : const [],
    notes: notes,
    spotted: spotted,
    viaLive: viaLive,
    finished: finished,
    // One recording, switched on at the trailhead and off on the way home.
    endedAt: viaLive ? startedAt.plusDays(trek.days - 1).add(const Duration(hours: 9)) : null,
  );
}

/// People walk these hills for years without meeting one.
final _rarities = RegExp(r'\b(bear|leopard|cat|wolf|tiger|elephant|panda)\b', caseSensitive: false);

/// The route up to [km]: every waypoint on the way, then where it stops.
List<double> _heights(Trek trek, double km) => [
  for (final waypoint in trek.waypoints)
    if (waypoint.km <= km) waypoint.altitudeM.toDouble(),
  trek.altitudeAt(km),
];

double _climbed(List<double> heights) {
  var total = 0.0;
  for (var i = 1; i < heights.length; i++) {
    if (heights[i] > heights[i - 1]) total += heights[i] - heights[i - 1];
  }
  return total;
}

/// A recorded line: the trail, with the wobble a phone in a pocket has. It
/// takes 15 minutes a kilometre and another minute for every ten metres up.
List<TrackPoint> _trace(Trek trek, double km, Duration onFoot, Dice dice) {
  const steps = 80;
  double heightAt(int step) => trek.altitudeAt(km * step / steps);

  final minutes = <double>[0];
  for (var step = 1; step <= steps; step++) {
    final climb = heightAt(step) - heightAt(step - 1);
    minutes.add(minutes.last + km / steps * 15 + (climb > 0 ? climb / 10 : 0));
  }
  return [
    for (var step = 0; step <= steps; step++)
      TrackPoint(
        km: (km * step / steps * 100).round() / 100,
        altitudeM: heightAt(step).round() + (step == 0 || step == steps ? 0 : dice.between(-5, 5)),
        t: (onFoot.inSeconds * minutes[step] / minutes.last).round(),
      ),
  ];
}
