import '../../domain/domain.dart';

/// What happened when a leader scanned a boarding pass.
sealed class CheckInResult {
  const CheckInResult();
}

/// Everyone on the booking is now checked in.
class CheckInOk extends CheckInResult {
  const CheckInOk(this.booking);

  final Booking booking;
}

class CheckInAlreadyIn extends CheckInResult {
  const CheckInAlreadyIn(this.booking);

  final Booking booking;
}

/// A real pass, but for a batch this leader is not running.
class CheckInWrongBatch extends CheckInResult {
  const CheckInWrongBatch(this.batch);

  final Batch? batch;
}

/// No such booking on this phone.
class CheckInUnknown extends CheckInResult {
  const CheckInUnknown();
}

class CheckInCancelled extends CheckInResult {
  const CheckInCancelled(this.booking);

  final Booking booking;
}
