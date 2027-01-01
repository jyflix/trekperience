import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'batches.dart';
import 'bookings.dart';
import 'notices.dart';
import 'store_access.dart';
import 'treks.dart';

/// Tells the people who count on somebody what has changed for them, after an
/// admin has changed [before] into [after]: paused the account, let it back in,
/// or given it another role.
///
/// Nobody but the person themselves is told why.
class StandingNews {
  const StandingNews(this._store, this.before, this.after);

  final StoreAccess<Object?> _store;
  final AppUser before;
  final AppUser after;

  void tell() {
    if (before.sellsBatches != after.sellsBatches) _tellBuyers();
    if (before.leadsBatches != after.leadsBatches) _tellOrganisers();
    if (!before.suspended && after.suspended) _tellWhoeverRunsTheirTrips();
  }

  /// Whoever has a seat with an organiser, and whoever leads for them. Not those
  /// who are out already: they walk on with their leader, and nothing changes
  /// for them.
  void _tellBuyers() {
    final company = after.company ?? after.name;
    final back = after.sellsBatches;
    final title = back ? '$company is back' : '$company has stopped selling seats';
    final leading = <String, int>{};
    // The soonest last, so that it stands on top of the others.
    for (final batch in _batches(
      (batch) => batch.organiserId == after.id && batch.status == BatchStatus.open,
    ).reversed) {
      if (batch.leaderId case final id?) leading[id] = (leading[id] ?? 0) + 1;
      for (final booking in _store.peek(batchBookingsProvider(batch.id))) {
        if (booking.isCancelled || booking.userId == after.id) continue;
        final what =
            'Your ${booking.heads == 1 ? 'seat' : '${booking.heads} seats'} '
            'on ${_what(batch)}';
        final stay = booking.heads == 1 ? 'stays booked' : 'stay booked';
        final mayLeave =
            booking.status == BookingStatus.confirmed && !_store.peek(wasWalkedProvider(batch.id));
        _send(
          booking.userId,
          title,
          back
              ? '$what $stay, and the batch is looked after again.'
                    '${mayLeave ? ' If you cancel now, the usual refund steps count.' : ''}'
              : '$what $stay. Until this is settled the organiser cannot change the batch, and '
                    'only an admin can call it off. You will hear from us when they are back.'
                    '${mayLeave ? ' If you cancel before that, all ${rupees(booking.fare.total)} comes back.' : ''}',
          Routes.pass(booking.id),
          isSetback: !back,
        );
      }
    }
    for (final MapEntry(key: leaderId, value: count) in leading.entries) {
      _send(
        leaderId,
        title,
        back
            ? 'You lead ${counted(count, 'batch', 'batches')} of theirs, and they can change '
                  '${count == 1 ? 'it' : 'them'} again.'
            : 'You lead ${counted(count, 'batch', 'batches')} of theirs. Until this is settled '
                  'nobody can change ${count == 1 ? 'it' : 'them'}, and only an admin can call '
                  '${count == 1 ? 'it' : 'them'} off.',
        Routes.roster,
        isSetback: !back,
      );
    }
  }

  /// The organisers of the batches somebody was going to lead, once each.
  void _tellOrganisers() {
    final byOrganiser = <String, List<Batch>>{};
    for (final batch in _batches((batch) => batch.leaderId == after.id)) {
      (byOrganiser[batch.organiserId] ??= []).add(batch);
    }
    for (final MapEntry(key: organiserId, value: batches) in byOrganiser.entries) {
      final which = batches.length == 1
          ? _what(batches.single)
          : '${counted(batches.length, 'batch', 'batches')}, first ${_what(batches.first)}';
      _send(
        organiserId,
        after.leadsBatches ? '${after.name} can lead again' : '${after.name} cannot lead for now',
        after.leadsBatches
            ? 'You have them down for $which.'
            : 'You have them down for $which. Put somebody else in charge.',
        Routes.editBatch(batches.first.id),
        isSetback: !after.leadsBatches,
      );
    }
  }

  /// Whoever expects somebody on a batch: they may still come.
  void _tellWhoeverRunsTheirTrips() {
    for (final booking in _store.peek(bookingsProvider)) {
      if (booking.userId != after.id || booking.isCancelled) continue;
      for (final batch in _batches((batch) => batch.id == booking.batchId)) {
        final body = batch.status == BatchStatus.onTrail
            ? 'They are booked on ${_what(batch)}, which is under way. They can still send an SOS, '
                  'but not write in the batch room.'
            : 'Their ${counted(booking.heads, 'seat')} on ${_what(batch)} '
                  '${booking.heads == 1 ? 'stays' : 'stay'} booked. They can still cancel, but not '
                  'write in the batch room.';
        final title = '${after.name}’s account is paused';
        _send(batch.organiserId, title, body, Routes.editBatch(batch.id));
        if (batch.leaderId case final leaderId?) _send(leaderId, title, body, Routes.roster);
      }
    }
  }

  /// Batches that are not over, soonest first.
  List<Batch> _batches(bool Function(Batch) which) => [
    for (final batch in _store.peek(batchesProvider))
      if (!batch.isOver && which(batch)) batch,
  ]..sort((a, b) => a.start.compareTo(b.start));

  String _what(Batch batch) =>
      '${_store.peek(trekByIdProvider(batch.trekId))?.name ?? 'a trek'}, ${shortDate(batch.start)}';

  void _send(String to, String title, String body, String route, {bool isSetback = false}) => _store
      .peek(noticesProvider.notifier)
      .send(
        to: to,
        kind: NoticeKind.batch,
        title: title,
        body: body,
        route: route,
        isSetback: isSetback,
      );
}
