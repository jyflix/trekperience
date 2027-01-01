import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';
import 'leader_batches.dart';

enum ScanKind {
  /// Everyone on the pass is checked in.
  here,
  alreadyHere,

  /// A real pass, for another day or another leader.
  otherBatch,
  cancelled,

  /// A real pass, for a booking this phone has never heard of.
  unknown,

  /// One of ours, but its check does not add up.
  damaged,

  /// Some other code altogether.
  notAPass,
}

/// What came of holding up one pass.
class ScanOutcome {
  const ScanOutcome(this.kind, {this.booking, this.batch, this.code = ''});

  final ScanKind kind;
  final Booking? booking;

  /// The batch the pass is for, when it is known.
  final Batch? batch;
  final String code;

  bool get isHere => kind == ScanKind.here || kind == ScanKind.alreadyHere;
}

/// Reads passes for one batch, see [scannedBatchProvider]. Everything happens on the
/// phone: the pass carries its own check and the roster is already here.
final scanDeskProvider = Provider<ScanDesk>(ScanDesk.new);

class ScanDesk {
  ScanDesk(this._ref);

  final Ref _ref;

  /// Takes what the camera saw, word for word.
  ScanOutcome read(String raw) {
    final pass = BoardingPass.tryParse(raw);
    if (pass != null) return _check(pass);
    return ScanOutcome(raw.trim().startsWith('TREK1|') ? ScanKind.damaged : ScanKind.notAPass);
  }

  /// Takes the code under the QR, such as TRK-A56DA.
  ScanOutcome type(String code) {
    final booking = find(code);
    final batch = booking == null ? null : _ref.read(batchByIdProvider(booking.batchId));
    return booking == null || batch == null
        ? ScanOutcome(ScanKind.unknown, code: code)
        : _check(BoardingPass.of(booking, batch));
  }

  Booking? find(String code) {
    for (final booking in _ref.read(bookingsProvider)) {
      if (booking.code == code) return booking;
    }
    return null;
  }

  ScanOutcome _check(BoardingPass pass) {
    final today = _ref.read(scannedBatchProvider);
    final result = _ref
        .read(bookingsProvider.notifier)
        // Without a batch today nobody can be checked in, so no batch matches.
        .checkInByPass(pass, batchId: today?.id ?? 'none');
    return switch (result) {
      CheckInOk(:final booking) => ScanOutcome(
        ScanKind.here,
        booking: booking,
        batch: today,
        code: pass.code,
      ),
      CheckInAlreadyIn(:final booking) => ScanOutcome(
        ScanKind.alreadyHere,
        booking: booking,
        batch: today,
        code: pass.code,
      ),
      CheckInWrongBatch(:final batch) => ScanOutcome(
        ScanKind.otherBatch,
        booking: find(pass.code),
        batch: batch,
        code: pass.code,
      ),
      CheckInCancelled(:final booking) => ScanOutcome(
        ScanKind.cancelled,
        booking: booking,
        batch: today,
        code: pass.code,
      ),
      CheckInUnknown() => ScanOutcome(ScanKind.unknown, code: pass.code),
    };
  }
}
