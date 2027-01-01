import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import 'sample.dart';

void main() {
  group('the route', () {
    test('goes through every waypoint', () {
      for (final waypoint in ridge.waypoints) {
        expect(ridge.altitudeAt(waypoint.km), closeTo(waypoint.altitudeM, .001));
      }
    });

    test('never rises above or dips below the waypoints around it', () {
      for (var km = -1.0; km <= ridge.routeKm + 1; km += .05) {
        final before = ridge.waypoints.lastWhere(
          (waypoint) => waypoint.km <= km,
          orElse: () => ridge.waypoints.first,
        );
        final after = ridge.waypointAfter(km) ?? ridge.waypoints.last;
        final (low, high) = before.altitudeM < after.altitudeM
            ? (before.altitudeM, after.altitudeM)
            : (after.altitudeM, before.altitudeM);
        expect(ridge.altitudeAt(km), inInclusiveRange(low - .001, high + .001), reason: 'at $km');
      }
    });

    test('counts climbs and ignores descents', () {
      expect(ridge.ascentM, 400 + 600 + 500);
      expect(ridge.routeKm, 13);
    });

    test('knows what comes next, and that nothing comes after the end', () {
      expect(ridge.waypointAfter(0)!.name, 'First camp');
      expect(ridge.waypointAfter(4)!.name, 'High camp');
      expect(ridge.waypointAfter(13), isNull);
    });

    test('survives two waypoints at the same spot and having none at all', () {
      final doubled = ridge.copyWith(waypoints: [...ridge.waypoints, ridge.waypoints.last]);
      for (var km = 0.0; km <= 13; km += .5) {
        expect(doubled.altitudeAt(km).isFinite, isTrue);
      }
      final empty = ridge.copyWith(waypoints: []);
      expect(empty.altitudeAt(3), 2000);
      expect(empty.routeKm, 0);
      expect(empty.ascentM, 0);
    });
  });

  test('being closed is separate from being in season', () {
    final closed = ridge.copyWith(access: Access.closed);
    expect(closed.isClosed, isTrue);
    expect(closed.isInSeason(5), isTrue);
    expect(ridge.isClosed, isFalse);
    expect(ridge.isInSeason(7), isFalse);
    expect(Access.values.last, Access.closed);
    expect(Access.closed.label, 'Closed for now');
  });

  group('JSON', () {
    test('brings everything back', () {
      final trek = ridge.copyWith(
        permits: const [Permit(name: 'Entry', where: 'Gate', note: 'Bring ID')],
        sources: const ['https://example.in/ridge'],
        checkedOn: '2026-05-31',
        organiserId: 'u-meera',
        status: TrekStatus.paused,
        access: Access.permitOnly,
        rating: 4.3,
        ratingCount: 7,
      );
      final saved = jsonEncode(trek.toJson());
      final back = Trek.fromJson(jsonDecode(saved) as Map<String, Object?>);
      expect(jsonEncode(back.toJson()), saved);
      expect(back.sources, ['https://example.in/ridge']);
      expect(back.checkedOn, '2026-05-31');
    });

    test('never opens or publishes a trek it cannot read', () {
      final trek = Trek.fromJson({
        ...ridge.toJson(),
        'access': 'something-new',
        'status': 'something-new',
      });
      expect(trek.access, Access.closed);
      expect(trek.status, TrekStatus.inReview);
    });

    test('fills gaps instead of failing', () {
      final trek = Trek.fromJson(const {'id': 'bare', 'name': 7, 'waypoints': 'none'});
      expect(trek.id, 'bare');
      expect(trek.name, '');
      expect(trek.waypoints, isEmpty);
      expect(trek.sources, isEmpty);
      expect(trek.checkedOn, '');
    });
  });
}
