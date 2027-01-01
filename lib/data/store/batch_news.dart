import '../../app/routes.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'audit.dart';
import 'bookings.dart';
import 'notices.dart';
import 'store_access.dart';
import 'treks.dart';
import 'users.dart';

/// Says what an organiser has changed on a batch: to the people who planned
/// around it, and in the record. Always what it was beside what it is.
class BatchNews {
  const BatchNews(this._store, this.before, this.after, {this.reason = ''});

  final StoreAccess<Object?> _store;
  final Batch before;
  final Batch after;
  final String reason;

  String get _trek => _store.peek(trekByIdProvider(after.trekId))?.name ?? 'Your trek';

  String get _why => reason.trim().isEmpty ? '' : ' ${asSentence(reason)}';

  /// Tells everyone who counts on the batch, if it is something they planned
  /// around.
  ///
  /// [leaderToo] is false when somebody else takes over in the same step.
  /// Whoever comes hears the whole plan anyway, and whoever goes does not need
  /// it.
  void tell({bool leaderToo = true}) {
    final otherDays = !after.hasDaysOf(before);
    final otherPlace =
        before.reportAt != after.reportAt || before.meetingPoint != after.meetingPoint;
    if (!otherDays && !otherPlace) return;
    final news = otherDays ? _days() : _place();
    void send(String to, String body, String route) => _store
        .peek(noticesProvider.notifier)
        .send(to: to, kind: NoticeKind.batch, title: news.title, body: body, route: route);

    for (final booking in _store.peek(batchBookingsProvider(after.id))) {
      if (booking.isCancelled) continue;
      final leave = switch (booking.moved) {
        final moved? when otherDays =>
          ' If that does not suit you, cancel by ${shortDate(moved.freeUntil)} and you get all '
              '${rupees(booking.fare.total)} back.',
        _ => '',
      };
      send(booking.userId, '${news.body}$leave', Routes.pass(booking.id));
    }
    if (after.leaderId case final leaderId? when leaderToo) {
      send(leaderId, news.body, Routes.roster);
    }
  }

  /// Tells everyone who booked who walks in front of them from now on. The
  /// leaders themselves hear it from `Batches`.
  void tellWhoLeads() {
    AppUser? leading(Batch batch) => _store.peek(userByIdProvider(batch.leaderId ?? ''));
    final (title, body) = switch ((leading(before), leading(after))) {
      (null, null) => (null, ''),
      (null, final now?) => (
        '$_trek is led by ${now.name}',
        'You can call ${now.firstName} from the batch room.',
      ),
      (final was?, final now?) => (
        '$_trek has a new leader',
        '${now.name} leads it, not ${was.name}. '
            'You can call ${now.firstName} from the batch room.',
      ),
      (final was?, null) => (
        '$_trek has no leader for now',
        '${was.name} does not lead it any more, and you will hear who does. '
            'Until then, ask the organiser in the batch room.',
      ),
    };
    if (title == null) return;
    for (final booking in _store.peek(batchBookingsProvider(after.id))) {
      if (booking.isCancelled) continue;
      _store
          .peek(noticesProvider.notifier)
          .send(
            to: booking.userId,
            kind: NoticeKind.batch,
            title: title,
            body: body,
            route: Routes.room(after.id),
            isSetback: after.leaderId == null,
          );
    }
  }

  ({String title, String body}) _days() => (
    title: before.start.isSameDay(after.start)
        ? '$_trek now ends on ${shortDate(after.end)}'
        : '$_trek has moved to ${shortDate(after.start)}',
    body:
        'It runs ${daysInWords(after.start, after.end)} now, '
        'not ${daysInWords(before.start, before.end)}.$_why '
        'Report at ${after.meetingPoint}, $_reportTime.$_wasPlace',
  );

  String get _reportTime => Format.time(after.reportsAt);

  /// " It was The lower gate, 6:30 am.", or nothing when both are as they were.
  String get _wasPlace {
    final was = [
      if (after.meetingPoint != before.meetingPoint) before.meetingPoint,
      if (after.reportAt != before.reportAt) Format.time(before.reportsAt),
    ];
    return was.isEmpty ? '' : ' It was ${was.join(', ')}.';
  }

  ({String title, String body}) _place() => (
    title: 'New plan for $_trek',
    body:
        'Report at ${after.meetingPoint} on ${shortDate(after.start)}, $_reportTime.'
        '$_wasPlace$_why',
  );

  /// What an admin reads later, when somebody complains about a changed trip.
  void record() {
    final changes = [
      if (before.days != after.days) '${before.days} to ${counted(after.days, 'day')}',
      if (before.priceInr != after.priceInr)
        'price ${rupees(before.priceInr)} to ${rupees(after.priceInr)}',
      if (before.capacity != after.capacity) 'seats ${before.capacity} to ${after.capacity}',
      if (before.offlineSeats != after.offlineSeats)
        'sold outside the app ${before.offlineSeats} to ${after.offlineSeats}',
      if (before.reportAt != after.reportAt)
        'report at $_reportTime, not ${Format.time(before.reportsAt)}',
      if (before.meetingPoint != after.meetingPoint)
        'meet at ${after.meetingPoint}, not ${before.meetingPoint}',
      if (before.note != after.note) 'a new note',
    ];
    final moved = !before.start.isSameDay(after.start);
    if (!moved && changes.isEmpty) return;
    final booked = _store.peek(headsProvider(after.id));
    final was = shortDate(before.start);
    final what = moved
        ? 'Moved $_trek from $was to ${shortDate(after.start)}'
        : 'Changed $_trek, $was';
    _store
        .peek(auditProvider.notifier)
        .record(
          '${[what, if (changes.isNotEmpty) changes.join(', ')].join(': ')}.'
          '${booked == 0 ? '' : ' ${counted(booked, 'person', 'people')} booked.'}$_why',
        );
  }
}
