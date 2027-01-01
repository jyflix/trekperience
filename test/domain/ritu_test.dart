import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  test('every month belongs to exactly one ritu', () {
    expect([for (final ritu in Ritu.values) ...ritu.months]..sort(), [
      for (var month = 1; month <= 12; month++) month,
    ]);
    expect(Ritu.of(1), Ritu.shishir);
    expect(Ritu.of(3), Ritu.vasant);
    expect(Ritu.of(8), Ritu.varsha);
    expect(Ritu.of(12), Ritu.hemant);
  });
}
