import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'notices.dart';
import 'store_access.dart';
import 'treks.dart';

/// Tells the person who booked, the organiser and the leader what the
/// signed-in account has just changed about a booking on [batch].
class BookingNews {
  const BookingNews(this._store, this.batch);

  final StoreAccess<Object?> _store;
  final Batch batch;

  AppUser get _me => _store.me;

  Trek? get _trek => _store.peek(trekByIdProvider(batch.trekId));

  /// "Brahmatal, 15 Jan"
  String get _what => '${_trek?.name ?? 'Trek'}, ${shortDate(batch.start)}';

  void booked(Booking booking) {
    final seats = counted(booking.heads, 'seat');
    final goes = booking.bookerGoes;
    final trek = _trek?.name ?? 'your trek';
    _tell(
      booking.userId,
      goes ? 'You are going to $trek' : 'Booked for others: $trek',
      '$seats for ${shortDate(batch.start)}. ${goes ? 'Your' : 'The'} pass is ${booking.code}.',
      Routes.pass(booking.id),
    );
    _tellOrganiser(
      '$seats booked on $_what',
      '${_me.name} paid ${rupees(booking.fare.total)} by ${booking.paidWith}.',
    );
    _tellLeader(
      goes ? '${_me.firstName} is joining $_what' : '${_me.firstName} booked for others on $_what',
      '$seats added to your roster.',
    );
  }

  /// [booking] is already cancelled, by the person who booked or by the
  /// organiser.
  void cancelled(Booking booking) {
    final seats = counted(booking.heads, 'seat');
    final refund = booking.refundInr ?? 0;
    final byOther = booking.cancelledByOther;
    _tell(
      booking.userId,
      'Booking cancelled: $_what',
      byOther
          ? [
              '${_me.company ?? _me.name} cancelled it.',
              asSentence(booking.cancelReason),
              _back(booking, refund),
            ].where((part) => part.isNotEmpty).join(' ')
          // Why it is more than the steps would give, if it is.
          : [_back(booking, refund), booking.cancelReason].join(' ').trim(),
      Routes.pass(booking.id),
      isSetback: true,
    );
    if (!byOther) {
      _tellOrganiser(
        '$seats freed on $_what',
        '${_me.name} cancelled and gets ${rupees(refund)} back.'
            '${booking.cancelReason.isEmpty ? '' : ' That is all of it, because you are not selling seats for now.'}',
        isSetback: true,
      );
    }
    _tellLeader(
      '${booking.leadName} is not coming on $_what',
      '${byOther ? '${_me.company ?? _me.name} cancelled the booking. ' : ''}'
          '$seats taken off your roster.',
      isSetback: true,
    );
  }

  /// The organiser has called the whole batch off.
  void calledOff(Booking booking) => _tell(
    booking.userId,
    '${_trek?.name ?? 'Your trek'} on ${shortDate(batch.start)} is called off',
    [
      if (booking.cancelReason.isNotEmpty) asSentence(booking.cancelReason),
      'You get all ${rupees(booking.refundInr ?? 0)} back.',
    ].join(' '),
    Routes.pass(booking.id),
    isSetback: true,
  );

  /// [gone] has given up their seat on [booking]; the others still go.
  void seatGivenUp(Booking booking, FormerSeat gone) {
    final left = counted(booking.heads, 'seat stays', 'seats stay');
    _tell(
      booking.userId,
      'One seat given up: $_what',
      '${_back(booking, gone.refundInr)} $left booked.',
      Routes.pass(booking.id),
      isSetback: true,
    );
    _tellOrganiser(
      '1 seat freed on $_what',
      '${gone.person.name} is not coming. ${_me.name} gets ${rupees(gone.refundInr)} back, and '
          '$left booked.',
      isSetback: true,
    );
    _tellLeader(
      '${gone.person.name} is not coming on $_what',
      '1 seat taken off your roster.',
      isSetback: true,
    );
  }

  /// Somebody else goes on the seat of [gone].
  void personReplaced(Booking booking, FormerSeat gone) {
    final news = '${gone.takenBy} comes instead of ${gone.person.name}';
    _tell(
      booking.userId,
      'A new name on $_what',
      '$news. The pass and its code stay the same.'
          '${(_trek?.permits ?? const []).isEmpty ? '' : ' Look at the permits again: they go by who is coming.'}',
      Routes.pass(booking.id),
    );
    _tellOrganiser('A new name on $_what', '$news, on the booking of ${_me.name}.');
    _tellLeader('A new name on $_what', '$news. Your roster has the change.');
  }

  /// The leader has everybody on [booking].
  void allIn(Booking booking) => _tell(
    booking.userId,
    booking.bookerGoes ? 'You are checked in' : 'Your people are checked in',
    '${_me.firstName} has everyone on ${booking.code} on the roster.'
    '${booking.bookerGoes ? ' Have a good walk.' : ''}',
    Routes.pass(booking.id),
  );

  String _back(Booking booking, int refund) => refund == 0
      ? 'It was too close to the start for a refund.'
      : '${rupees(refund)} is on its way back to your ${booking.paidWith}.';

  void _tellOrganiser(String title, String body, {bool isSetback = false}) =>
      _tell(batch.organiserId, title, body, Routes.editBatch(batch.id), isSetback: isSetback);

  /// Nobody has to be told what they did themselves.
  void _tellLeader(String title, String body, {bool isSetback = false}) {
    final leaderId = batch.leaderId;
    if (leaderId != null && leaderId != _me.id) {
      _tell(leaderId, title, body, Routes.roster, isSetback: isSetback);
    }
  }

  void _tell(String userId, String title, String body, String route, {bool isSetback = false}) =>
      _store
          .peek(noticesProvider.notifier)
          .send(
            to: userId,
            kind: NoticeKind.booking,
            title: title,
            body: body,
            route: route,
            isSetback: isSetback,
          );
}
