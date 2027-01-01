import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../core/scenery/noise.dart' show lerp, smoothstep;
import '../../domain/domain.dart';
import 'departures.dart';

/// One trek's line on the season board.
@immutable
class SeasonRow {
  const SeasonRow({required this.trek, required this.lanes, required this.planned});

  final Trek trek;

  /// Batches that run into each other are kept on lanes of their own.
  final List<List<Departure>> lanes;

  /// Has a batch ahead or on the trail. The others only show where they walked.
  final bool planned;

  Iterable<Departure> get all => lanes.expand((lane) => lane);

  /// The first batch that starts after [day].
  Departure? nextAfter(DateTime day) {
    Departure? next;
    for (final d in all) {
      if (day.daysUntil(d.batch.start) > 0 &&
          (next == null || d.batch.start.isBefore(next.batch.start))) {
        next = d;
      }
    }
    return next;
  }
}

/// A row for every trek, those that leave soonest first and the ones that only
/// have a past at the end. Called-off batches are not on the board.
List<SeasonRow> seasonRows(Iterable<Departure> departures) {
  final byTrek = <String, List<Departure>>{};
  for (final d in departures) {
    if (d.batch.status != BatchStatus.cancelled) (byTrek[d.trek.id] ??= []).add(d);
  }
  DateTime first(SeasonRow row) => [
    for (final d in row.all)
      if (!d.batch.isOver || !row.planned) d.batch.start,
  ].reduce((a, b) => a.isBefore(b) ? a : b);

  return [
    for (final own in byTrek.values)
      SeasonRow(trek: own.first.trek, lanes: _lanes(own), planned: own.any((d) => !d.batch.isOver)),
  ]..sort((a, b) {
    if (a.planned != b.planned) return a.planned ? -1 : 1;
    return a.planned ? first(a).compareTo(first(b)) : first(b).compareTo(first(a));
  });
}

List<List<Departure>> _lanes(List<Departure> own) {
  final lanes = <List<Departure>>[];
  for (final d in [...own]..sort((a, b) => a.batch.start.compareTo(b.batch.start))) {
    final free = lanes
        .where((lane) => lane.last.batch.end.daysUntil(d.batch.start) > 0)
        .firstOrNull;
    free == null ? lanes.add([d]) : free.add(d);
  }
  return lanes;
}

DateTime mondayOf(DateTime day) => day.dateOnly.plusDays(1 - day.weekday);

/// The stretch of time the board covers, in whole weeks from a Monday.
@immutable
class SeasonSpan {
  const SeasonSpan(this.origin, this.weeks);

  /// From the first batch there ever was to half a year from now, or to the
  /// last batch when that is later.
  factory SeasonSpan.of(Iterable<Departure> departures, DateTime today) {
    var first = today, last = today.plusDays(26 * 7);
    for (final d in departures) {
      if (d.batch.start.isBefore(first)) first = d.batch.start;
      if (d.batch.end.isAfter(last)) last = d.batch.end;
    }
    final origin = mondayOf(first);
    return SeasonSpan(origin, origin.daysUntil(last) ~/ 7 + 1);
  }

  final DateTime origin;
  final int weeks;

  DateTime weekStart(int week) => origin.plusDays(week * 7);

  int weekOf(DateTime day) => (origin.daysUntil(day) / 7).floor().clamp(0, weeks - 1);

  @override
  bool operator ==(Object other) =>
      other is SeasonSpan && other.origin == origin && other.weeks == weeks;

  @override
  int get hashCode => Object.hash(origin, weeks);
}

/// A row where it stands at the moment. [open] is 1 while it has a batch in
/// sight and 0 when its lane is only a thin line.
typedef PlacedRow = ({SeasonRow row, double top, double height, double presence, double open});

/// What a finger landed on.
typedef BoardHit = ({SeasonRow row, Departure? batch, Departure? next});

/// Where everything is on the board for a given moment in time. The painter,
/// the finger and the screen reader all ask here.
@immutable
class BoardLayout {
  const BoardLayout({required this.rows, required this.span, required this.width, this.scale = 1});

  final List<SeasonRow> rows;
  final SeasonSpan span;
  final double width;

  /// Larger text needs taller rows.
  final double scale;

  static const dayWidth = 10.0, weekWidth = dayWidth * 7;

  /// The chosen week stands here, with one week of the past to its left.
  static const gateLeft = 72.0;

  double get capHeight => 56 * scale;

  /// Between the cap and the first row.
  double get rowsTop => capHeight + 14;

  double get nameHeight => 21 * scale;

  static const _laneGap = 5.0, _rowGap = 14.0;

  double get contentWidth => (span.weeks - 1) * weekWidth + width;

  double xOf(DateTime day, double offset) =>
      gateLeft + span.origin.daysUntil(day) * dayWidth - offset;

  double laneHeight(double open) => lerp(7, 25 * scale, open);

  double _rowHeight(SeasonRow row, double open) =>
      nameHeight +
      laneHeight(open) +
      (row.lanes.length - 1) * (laneHeight(1) + _laneGap) * open +
      _rowGap;

  /// 1 with a batch in sight, and less the further off the nearest one is.
  double _open(SeasonRow row, double offset) {
    final from = (offset - gateLeft) / dayWidth, to = from + width / dayWidth;
    var away = double.infinity;
    for (final d in row.all) {
      final start = span.origin.daysUntil(d.batch.start).toDouble();
      final end = start + d.batch.days;
      away = math.min(away, math.max(0, math.max(from - end, start - to)));
    }
    return 1 - smoothstep(0, 10, away);
  }

  List<PlacedRow> placed(double offset) {
    var top = rowsTop;
    final out = <PlacedRow>[];
    for (final row in rows) {
      final open = _open(row, offset);
      // A trek that is only part of the past rises when that past comes near.
      final presence = row.planned ? 1.0 : open;
      if (presence <= 0) continue;
      final height = _rowHeight(row, open) * presence;
      out.add((row: row, top: top, height: height, presence: presence, open: open));
      top += height;
    }
    return out;
  }

  double heightAt(double offset) =>
      placed(offset).fold(rowsTop, (sum, place) => sum + place.height) + 6;

  /// The lane a batch lies on, from edge to edge.
  Rect laneOf(PlacedRow place, int lane) => Rect.fromLTWH(
    0,
    place.top + nameHeight + lane * (laneHeight(1) + _laneGap) * place.open,
    width,
    laneHeight(place.open),
  );

  Rect barOf(Departure d, Rect lane, double offset) => Rect.fromLTWH(
    xOf(d.batch.start, offset) + 1,
    lane.top,
    d.batch.days * dayWidth - 2,
    lane.height,
  );

  /// The batch a row has waiting beyond the right edge, when nothing of it is
  /// in sight.
  Departure? beyond(SeasonRow row, double offset) {
    for (final d in row.all) {
      final x = xOf(d.batch.start, offset);
      if (x < width && x + d.batch.days * dayWidth > 0) return null;
    }
    final edge = span.origin.plusDays(((offset - gateLeft + width) / dayWidth).floor() - 1);
    return row.nextAfter(edge);
  }

  BoardHit? hit(Offset at, double offset) {
    for (final place in placed(offset)) {
      if (at.dy < place.top || at.dy > place.top + place.height) continue;
      Departure? touched;
      var best = 23.0;
      for (final (i, batches) in place.row.lanes.indexed) {
        final lane = laneOf(place, i);
        for (final d in batches) {
          final bar = barOf(d, lane, offset);
          final dx = math.max(0.0, math.max(bar.left - at.dx, at.dx - bar.right));
          final dy = (at.dy - bar.center.dy).abs() - bar.height / 2;
          // A one-day batch is a sliver, so a finger beside it counts.
          final off = dx + math.max(0, dy) * 2;
          if (off < best) (best, touched) = (off, d);
        }
      }
      final next = touched == null && at.dx > width - 110 ? beyond(place.row, offset) : null;
      return (row: place.row, batch: touched, next: next);
    }
    return null;
  }
}
