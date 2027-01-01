import 'package:flutter/foundation.dart';

import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The parts of a batch that can have something wrong with them, in the order
/// they stand on the page.
enum BatchField { trek, start, seats, price, meeting, leader }

/// A batch while it is being written, before the store has seen it.
@immutable
class BatchDraft {
  const BatchDraft({
    required this.trek,
    this.start,
    required this.days,
    required this.capacity,
    this.outside = 0,
    this.priceInr,
    this.meetingPoint = '',
    this.reportAt = '06:30',
    this.note = '',
    this.leaderId,
  });

  /// A new date, filled in the way the last one on this trek was. Without one,
  /// the trek's own length and price are the start.
  factory BatchDraft.fresh(Trek trek, {required Iterable<Batch> mine, DateTime? start}) {
    final before = [...mine]..sort((a, b) => b.start.compareTo(a.start));
    final same = before.where((batch) => batch.trekId == trek.id).firstOrNull;
    return BatchDraft(
      trek: trek,
      start: start,
      days: trek.days,
      capacity: same?.capacity ?? before.firstOrNull?.capacity ?? 12,
      priceInr: same?.priceInr ?? trek.priceFromInr,
      // People meet where the drive to the trailhead leaves, if there is one.
      meetingPoint: same?.meetingPoint ?? trek.driveFrom ?? trek.base.name,
      reportAt: same?.reportAt ?? (trek.driveFrom == null ? '06:30' : '06:00'),
      note: same?.note ?? '',
    );
  }

  /// This draft as the start of one on [trek], after somebody thought better of
  /// the trek. Whatever they had changed since [first] and still fits comes
  /// along; the price, the place and the length belong to the trek.
  BatchDraft onto(
    Trek trek, {
    required BatchDraft first,
    required BatchDraft fresh,
    required DateTime today,
  }) {
    final day = start;
    final dayFits =
        day != null &&
        day != first.start &&
        today.daysUntil(day) > 0 &&
        MonthKind.of(trek, day.month) != MonthKind.shut;
    return BatchDraft(
      trek: trek,
      start: dayFits ? day : fresh.start,
      days: fresh.days,
      capacity: capacity == first.capacity ? fresh.capacity : capacity,
      outside: outside,
      priceInr: fresh.priceInr,
      meetingPoint: fresh.meetingPoint,
      reportAt: reportAt == first.reportAt ? fresh.reportAt : reportAt,
      note: note == first.note ? fresh.note : note,
      leaderId: leaderId,
    );
  }

  factory BatchDraft.of(Batch batch, Trek trek) => BatchDraft(
    trek: trek,
    start: batch.start,
    days: batch.days,
    capacity: batch.capacity,
    outside: batch.offlineSeats,
    priceInr: batch.priceInr,
    meetingPoint: batch.meetingPoint,
    reportAt: batch.reportAt,
    note: batch.note,
    leaderId: batch.leaderId,
  );

  final Trek trek;
  final DateTime? start;
  final int days;
  final int capacity;

  /// Seats sold outside the app.
  final int outside;
  final int? priceInr;
  final String meetingPoint;

  /// "06:30"
  final String reportAt;
  final String note;
  final String? leaderId;

  DateTime? get end => start?.plusDays(days - 1);

  /// What the parts of the app that only know batches can draw and price.
  Batch asBatch(DateTime today) => Batch(
    id: 'draft',
    trekId: trek.id,
    organiserId: '',
    start: start ?? today,
    days: days,
    capacity: capacity,
    offlineSeats: outside,
    priceInr: priceInr ?? 0,
    meetingPoint: meetingPoint,
    reportAt: reportAt,
    note: note,
    leaderId: leaderId,
  );

  @override
  bool operator ==(Object other) =>
      other is BatchDraft &&
      other.trek.id == trek.id &&
      other.start == start &&
      other.days == days &&
      other.capacity == capacity &&
      other.outside == outside &&
      other.priceInr == priceInr &&
      other.meetingPoint == meetingPoint &&
      other.reportAt == reportAt &&
      other.note == note &&
      other.leaderId == leaderId;

  @override
  int get hashCode => Object.hash(
    trek.id,
    start,
    days,
    capacity,
    outside,
    priceInr,
    meetingPoint,
    reportAt,
    note,
    leaderId,
  );
}

/// What the store would refuse, in words that stand beside the field. The
/// store has the last say; this only spares people a walk to the button.
Map<BatchField, String> problemsWith(
  BatchDraft draft, {
  required DateTime today,

  /// People who have booked in the app already.
  int booked = 0,

  /// The date it had, which may stay even on the morning itself.
  DateTime? was,

  /// Why the chosen leader cannot come, when that is so.
  String? leaderClash,
}) {
  final trek = draft.trek, start = draft.start;
  final sold = draft.outside + booked;
  final date = switch (start) {
    null => 'Pick the day it starts.',
    _ when was != null && start.isSameDay(was) => null,
    _ when today.daysUntil(start) < 1 => 'Pick a date after today.',
    _ when trek.avoidMonths.contains(start.month) =>
      '${trek.name} is closed or unsafe in ${Format.month(start.month)}.',
    _ => null,
  };
  final seats = switch (draft.capacity) {
    < 1 => 'A batch needs at least one seat.',
    final capacity when capacity < sold =>
      '${Format.plural(sold, 'seat is', 'seats are')} sold already, '
          'so it cannot hold fewer.',
    _ => null,
  };
  return {
    if (trek.isClosed)
      BatchField.trek: '${trek.name} is closed to trekkers right now, so no date can open on it.',
    BatchField.start: ?date,
    BatchField.seats: ?seats,
    if ((draft.priceInr ?? 0) < 1) BatchField.price: 'Say what one seat costs.',
    if (draft.meetingPoint.trim().isEmpty) BatchField.meeting: 'Say where people should meet.',
    BatchField.leader: ?leaderClash,
  };
}

/// How a month suits a trek.
enum MonthKind {
  /// One of its best months.
  good,

  /// Neither good nor shut: possible, and worth a word to those who come.
  between,

  /// Closed or unsafe. No date can open.
  shut;

  static MonthKind of(Trek trek, int month) => trek.avoidMonths.contains(month)
      ? shut
      : trek.bestMonths.contains(month)
      ? good
      : between;
}

/// The first day a date could open in the week from [monday], or null when
/// that whole week is past or shut.
DateTime? firstOpenDay(Trek trek, DateTime monday, DateTime today) {
  for (var i = 0; i < 7; i++) {
    final day = monday.plusDays(i);
    if (today.daysUntil(day) > 0 && MonthKind.of(trek, day.month) != MonthKind.shut) return day;
  }
  return null;
}

/// The month to open the calendar on: the next good one, this month included
/// when there is some of it left.
DateTime firstGoodMonth(Trek trek, DateTime today) {
  final tomorrow = today.plusDays(1);
  for (var i = 0; i < 12; i++) {
    final month = DateTime(tomorrow.year, tomorrow.month + i);
    if (trek.bestMonths.contains(month.month)) return month;
  }
  return DateTime(tomorrow.year, tomorrow.month);
}
