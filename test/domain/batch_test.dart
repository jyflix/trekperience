import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

Batch _batch(DateTime start, int days) => Batch(
  id: 'ba',
  trekId: 'ridge',
  organiserId: 'u-meera',
  start: start,
  days: days,
  capacity: 10,
  priceInr: 8000,
  meetingPoint: 'Gate',
);

void main() {
  test('counts trek days by the calendar, whatever the time of day', () {
    final batch = _batch(DateTime(2026, 2, 27), 4);
    expect(batch.end, DateTime(2026, 3, 2));
    expect(batch.dayNumberOn(DateTime(2026, 2, 26, 23, 59)), isNull);
    expect(batch.dayNumberOn(DateTime(2026, 2, 27, 0, 1)), 1);
    expect(batch.dayNumberOn(DateTime(2026, 3, 2, 23, 59)), 4);
    expect(batch.dayNumberOn(DateTime(2026, 3, 3)), isNull);
  });

  test('overlaps when a single day is shared, not when one follows the other', () {
    final first = _batch(DateTime(2026, 5, 1), 5);
    expect(first.overlaps(_batch(DateTime(2026, 5, 5), 3)), isTrue);
    expect(first.overlaps(_batch(DateTime(2026, 5, 6), 3)), isFalse);
    expect(first.overlaps(_batch(DateTime(2026, 4, 28), 3)), isFalse);
    expect(first.overlaps(_batch(DateTime(2026, 4, 1), 60)), isTrue);
  });

  test('can lose its leader and keep everything else', () {
    final led = _batch(DateTime(2026, 5, 1), 5).copyWith(leaderId: 'u-stanzin', note: 'Hi');
    expect(led.copyWith(capacity: 12).leaderId, 'u-stanzin');
    final json = led.withoutLeader().toJson();
    expect(json.remove('leaderId'), isNull);
    expect(json, led.toJson()..remove('leaderId'));
  });
}
