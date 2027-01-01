import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/util/format.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/features/discover/season_data.dart';

void main() {
  test('print reasons', () {
    for (final trek in catalogTreks) {
      for (final month in trek.avoidMonths) {
        // ignore: avoid_print
        print('${trek.id} ${Format.monthShort(month)}: ${avoidReason(trek, month)}');
      }
    }
  });
}
