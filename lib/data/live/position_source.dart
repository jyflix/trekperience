import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/phone/phone.dart';

/// One reading of where the phone is.
class Fix {
  const Fix({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.at,
    this.altitudeM,
  });

  final double lat;
  final double lng;

  /// The phone is somewhere within this many metres.
  final double accuracyM;
  final DateTime at;

  /// Above sea level, when the phone knows it.
  final double? altitudeM;
}

/// Why there is no usable position.
enum GpsTrouble {
  /// Location is switched off for the whole phone.
  off,

  /// The person said no this time; they can be asked again.
  denied,

  /// The app may not ask any more. Only the phone's settings can change it.
  blocked,

  /// Allowed and switched on, but the sky is not clear enough.
  weak,
}

/// Where positions come from: the phone's GPS, or a script in tests.
abstract interface class PositionSource {
  /// Asks for permission if it has to. Null when positions will come.
  Future<GpsTrouble?> prepare();

  /// Positions until cancelled, with the screen off as well. On Android
  /// [title] and [text] stand in the notification that keeps it alive.
  Stream<Fix> watch({required String title, required String text});

  /// One position, quickly, or null. Asks for permission only when [ask].
  Future<Fix?> current({bool ask = false});

  /// Opens the phone's own settings where [trouble] can be solved.
  Future<void> openSettings(GpsTrouble trouble);
}

final positionSourceProvider = Provider<PositionSource>((ref) => const GeolocatorSource());

class GeolocatorSource implements PositionSource {
  const GeolocatorSource();

  @override
  Future<GpsTrouble?> prepare() async {
    if (!await Geolocator.isLocationServiceEnabled()) return GpsTrouble.off;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    // Only now: Android drops a question that is asked during another one.
    if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
      await Phone.askToNotify();
    }
    return switch (permission) {
      LocationPermission.always || LocationPermission.whileInUse => null,
      LocationPermission.deniedForever => GpsTrouble.blocked,
      LocationPermission.denied || LocationPermission.unableToDetermine => GpsTrouble.denied,
    };
  }

  @override
  Stream<Fix> watch({required String title, required String text}) => Geolocator.getPositionStream(
    locationSettings: switch (defaultTargetPlatform) {
      _ when kIsWeb => const LocationSettings(accuracy: LocationAccuracy.best),
      TargetPlatform.android => AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 4,
        intervalDuration: const Duration(seconds: 4),
        // Plain GPS heights are measured from an ellipsoid that lies tens of
        // metres above the sea across India. This gives height above the sea.
        useMSLAltitude: true,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: title,
          notificationText: text,
          notificationChannelName: 'Trek tracking',
          notificationIcon: const AndroidResource(name: 'ic_notification'),
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
      TargetPlatform.iOS => AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 4,
        activityType: ActivityType.fitness,
        showBackgroundLocationIndicator: true,
      ),
      _ => const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 4),
    },
  ).map(_fix);

  @override
  Future<Fix?> current({bool ask = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
        return null;
      }
      return _fix(
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 12)),
        ),
      );
    } catch (_) {
      // No sky, no Play services, a web page without https: all the same to
      // whoever asked. An old position beats none.
      try {
        final last = await Geolocator.getLastKnownPosition();
        return last == null ? null : _fix(last);
      } catch (_) {
        return null;
      }
    }
  }

  @override
  Future<void> openSettings(GpsTrouble trouble) async {
    await (trouble == GpsTrouble.off
        ? Geolocator.openLocationSettings()
        : Geolocator.openAppSettings());
  }

  static Fix _fix(Position position) => Fix(
    lat: position.latitude,
    lng: position.longitude,
    accuracyM: position.accuracy,
    at: position.timestamp,
    altitudeM: position.hasAltitude ? position.altitude : null,
  );
}
