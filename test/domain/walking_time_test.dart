import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  Trek trek(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

  test('hours in a jeep are not hours on foot', () {
    // Six days, of which one is the drive to Lohajung.
    final brahmatal = trek('brahmatal');
    final all = brahmatal.itinerary.fold(0.0, (sum, day) => sum + day.hours);
    expect(brahmatal.hoursOnFoot, const Duration(hours: 22));
    expect(all, greaterThan(22));
  });

  for (final trek in catalogTreks) {
    test('${trek.name} takes the hours that its days say', () {
      final there = trek.walkingTime(0, trek.routeKm);
      // A route that is walked out and back is only told one way.
      final whole = there * (trek.distanceKm / trek.routeKm);
      final told = trek.hoursOnFoot;
      expect(told, greaterThan(const Duration(hours: 1)));
      expect(
        whole.inMinutes / told.inMinutes,
        inInclusiveRange(.97, 1.03),
        reason: '$whole for the route, $told for the days',
      );
      final pace = trek.distanceKm / (told.inMinutes / 60);
      expect(pace, inInclusiveRange(.4, 4.5), reason: '$pace km an hour');
    });
  }

  test('half a stage takes part of the time, and the climb more than the way down', () {
    for (final trek in catalogTreks) {
      final end = trek.routeKm, half = end / 2;
      final parts = trek.walkingTime(0, half) + trek.walkingTime(half, end);
      expect(
        (parts - trek.walkingTime(0, end)).abs(),
        lessThan(const Duration(minutes: 12)),
        reason: trek.id,
      );
    }
    final up = trek('hampta-pass');
    final top = up.waypoints.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a).km;
    expect(up.walkingTime(0, top), greaterThan(up.walkingTime(top, 0)));
  });
}
