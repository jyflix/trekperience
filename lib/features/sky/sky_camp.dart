import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/scenery/scene_spec.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import '../../domain/sky/sky_moment.dart';

/// Where one looks up from: a camp on a trek.
class SkyCamp {
  const SkyCamp({
    required this.trek,
    required this.name,
    required this.altitudeM,
    required this.spot,
    required this.tents,
  });

  /// The highest camp on the route, or where the trek begins when it has none.
  factory SkyCamp.on(Trek trek) {
    final camps = [
      for (final w in trek.waypoints)
        if (w.kind == WaypointKind.camp && !w.name.contains('(return)')) w,
    ]..sort((a, b) => b.altitudeM.compareTo(a.altitudeM));
    final base = trek.base, high = trek.high;
    if (camps.isEmpty) {
      return SkyCamp(
        trek: trek,
        name: base.name,
        altitudeM: base.altitudeM,
        spot: (lat: base.lat, lng: base.lng),
        tents: false,
      );
    }
    // Only the two ends of the climb have a position. The camp lies between
    // them, and ten kilometres either way move no star by more than a tenth of
    // a degree.
    final camp = camps.first;
    final topKm = trek.waypoints.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a).km;
    final t = topKm <= 0 ? 0.0 : (camp.km / topKm).clamp(0.0, 1.0);
    return SkyCamp(
      trek: trek,
      name: camp.name,
      altitudeM: camp.altitudeM,
      spot: (lat: base.lat + (high.lat - base.lat) * t, lng: base.lng + (high.lng - base.lng) * t),
      tents: true,
    );
  }

  final Trek trek;
  final String name;
  final int altitudeM;
  final Camp spot;

  /// Whether people sleep in tents here.
  final bool tents;

  SceneSpec get scene => trek.scene;
}

/// The trek asked for, else the one being walked, else the next one, else one
/// they have saved, else one that is open and in season.
final skyTrekProvider = Provider.family<Trek, String?>((ref, asked) {
  Trek? byId(String? id) => id == null ? null : ref.watch(trekByIdProvider(id));
  final today = ref.watch(todayProvider);
  Trek? pick() {
    final live = ref.watch(myLiveTrekProvider.select((l) => l.isOn ? l.trekId : null));
    final work = ref
        .watch(myBatchesProvider)
        .where((b) => b.status != BatchStatus.cancelled && today.daysUntil(b.end) >= 0)
        .firstOrNull;
    return byId(live) ??
        ref.watch(nextTripProvider)?.trek ??
        byId(work?.trekId) ??
        byId(ref.watch(savedTreksProvider).firstOrNull);
  }

  final treks = ref.watch(liveTreksProvider);
  return byId(asked) ??
      pick() ??
      treks.where((t) => !t.isClosed && t.isInSeason(today.month)).firstOrNull ??
      treks.firstOrNull ??
      ref.watch(treksProvider).first;
});

/// The first night of their next trip on this trek, when there is one ahead.
final nightOutProvider = Provider.family<DateTime?, String>((ref, trekId) {
  final trip = ref.watch(nextTripProvider);
  if (trip == null || trip.trek.id != trekId || trip.trek.days < 2) return null;
  final today = ref.watch(todayProvider);
  return today.daysUntil(trip.batch.start) > 0 ? trip.batch.start : null;
});
