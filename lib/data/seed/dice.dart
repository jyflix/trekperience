import 'dart:math';

import '../../domain/models/booking.dart';

/// Chance that always falls the same way.
///
/// Every part of the demo world rolls its own dice, named after what they
/// decide, so a trek added to the catalogue does not reshuffle the others.
class Dice {
  Dice(String topic) : _random = Random(_seedFrom(topic));

  final Random _random;

  /// A whole number from [low] to [high], both included.
  int between(int low, int high) => low + _random.nextInt(high - low + 1);

  bool chance(double share) => _random.nextDouble() < share;

  T pick<T>(List<T> from) => from[_random.nextInt(from.length)];

  /// Up to [count] different items, in random order.
  List<T> some<T>(Iterable<T> from, int count) =>
      ([...from]..shuffle(_random)).take(count).toList();

  /// "TRK-7KQ2M"
  String bookingCode() =>
      ['TRK-', for (var i = 0; i < 5; i++) pick(Booking.codeAlphabet.split(''))].join();

  /// FNV-1a. `String.hashCode` may change between releases of Dart.
  static int _seedFrom(String topic) {
    var hash = 0x811c9dc5;
    for (final unit in topic.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}
