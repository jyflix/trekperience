import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  group('Fare', () {
    test('adds extras per head, takes the discount off the base and puts GST on top', () {
      final fare = Fare.compute(
        pricePerHead: 9500,
        heads: 4,
        days: 5,
        extras: const Extras(offloading: true, transport: true, gearIds: {'spikes', 'poles'}),
        gearPrices: const {'spikes': 60, 'poles': 40, 'jacket': 80},
        discountPct: 5,
      );
      expect(fare.base, 38000);
      // 350 a day for the mule, 1,200 for the jeep, 100 a day for the gear.
      expect(fare.extras, 4 * (5 * 350 + 1200 + 5 * 100));
      expect(fare.discount, 1900);
      expect(fare.gst, ((38000 + 13800 - 1900) * 5 + 50) ~/ 100);
      expect(fare.total, fare.base + fare.extras - fare.discount + fare.gst);
    });

    test('rounds half a rupee up and always adds up', () {
      expect(Fare.compute(pricePerHead: 10, heads: 1, days: 1).gst, 1);
      for (var price = 1; price < 400; price += 7) {
        final fare = Fare.compute(pricePerHead: price, heads: 3, days: 2, discountPct: 10);
        expect(fare.total, fare.base - fare.discount + fare.gst);
      }
    });

    test('gives groups something off', () {
      expect([1, 3, 4, 5, 6, 12].map(Fare.groupDiscountPct), [0, 0, 5, 5, 10, 10]);
    });
  });

  group('RefundPolicy', () {
    final start = DateTime(2026, 6, 30);
    int refund(int daysBefore) =>
        RefundPolicy.refundFor(10000, start, DateTime(2026, 6, 30 - daysBefore, 23, 30));

    test('falls in steps on the exact days', () {
      expect(refund(45), 9500);
      expect(refund(30), 9500);
      expect(refund(29), 7000);
      expect(refund(15), 7000);
      expect(refund(14), 4000);
      expect(refund(7), 4000);
      expect(refund(6), 0);
      expect(refund(0), 0);
      expect(refund(-3), 0);
    });

    test('is whole when the organiser calls it off, however late', () {
      expect(
        RefundPolicy.refundFor(10000, start, DateTime(2026, 6, 29), cancelledByOrganiser: true),
        10000,
      );
    });

    test('shows the bands it applies', () {
      for (final band in RefundPolicy.bands) {
        expect(refund(band.minDays), 10000 * band.percent ~/ 100);
      }
    });
  });
}
