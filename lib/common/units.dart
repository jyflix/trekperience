import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util/format.dart';
import '../data/store/settings.dart';

/// Altitudes in the unit this person chose.
extension Units on WidgetRef {
  bool get feet => watch(settingsProvider.select((s) => s.feet));

  /// "3,810 m", or "12,500 ft" for people who think in feet.
  String altitude(num metres) => Format.altitude(metres, feet: feet);
}
