import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/dates.dart';
import '../../domain/models/booking.dart';

/// The only place the app asks what time it is, so tests and demos can choose.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's date, for everything that is worked out from it and then kept:
/// which batches are still to come, which trip is next.
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(TodayNotifier.new);

class TodayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => ref.watch(clockProvider)().dateOnly;

  /// Call this whenever the app comes back to the front. A phone on a trek goes
  /// days without starting the app afresh.
  void refresh() => state = ref.read(clockProvider)().dateOnly;
}

final idsProvider = Provider<Ids>((ref) => Ids());

/// Makes up ids. Random rather than counted, because a counter would start
/// again after a restart and hand out ids that are already saved.
class Ids {
  Ids([Random? random]) : _random = random ?? Random();

  final Random _random;

  /// `next('bk')` gives something like `bk-7kq2mvxa`. Safe to put in a route.
  String next(String prefix) => '$prefix-${_letters(8).toLowerCase()}';

  /// A booking code nobody else in [taken] has.
  String bookingCode(Set<String> taken) {
    while (true) {
      final code = 'TRK-${_letters(5)}';
      if (!taken.contains(code)) return code;
    }
  }

  String _letters(int length) => [
    for (var i = 0; i < length; i++)
      Booking.codeAlphabet[_random.nextInt(Booking.codeAlphabet.length)],
  ].join();
}
