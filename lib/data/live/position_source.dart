import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/phone/phone.dart';
import '../store/clock.dart';
import 'sea_level.dart';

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

  /// Past this age a position is where the phone was, and no longer where it
  /// is. On foot that is some two kilometres.
  static const goesStaleAfter = Duration(minutes: 30);

  Duration ageAt(DateTime now) => now.isAfter(at) ? now.difference(at) : Duration.zero;

  /// Whether it may still pass for where somebody is. However young, say how
  /// old it is.
  bool isCurrentAt(DateTime now) => ageAt(now) <= goesStaleAfter;

  /// Good to half a kilometre or worse: enough to know the valley, and no more.
  bool get isRough => accuracyM >= 500;

  /// How far from here the phone may be by [now], in metres: as vague as it was
  /// then, and as far as somebody walks since.
  double doubtAt(DateTime now) =>
      // A phone that does not say how vague it is says nought.
      (accuracyM > 0 ? accuracyM : 100) + ageAt(now).inSeconds * 1.4;

  /// The one of the two that says more about where the phone is at [now].
  static Fix? better(Fix? a, Fix? b, DateTime now) {
    if (a == null || b == null) return a ?? b;
    return b.doubtAt(now) < a.doubtAt(now) ? b : a;
  }
}

/// Why there is no usable position.
enum GpsTrouble {
  /// Location is switched off for the whole phone.
  off,

  /// The person said no this time; they can be asked again.
  denied,

  /// The app may not ask any more. Only the phone's settings can change it.
  blocked,

  /// Allowed, but only to within a kilometre or more: "Approximate" on Android,
  /// "Precise" switched off on an iPhone. No walk can be drawn from that.
  rough,

  /// Allowed and switched on, but the sky is not clear enough.
  weak,
}

/// Where positions come from: the phone's GPS, or a script in tests.
abstract interface class PositionSource {
  /// Asks for permission if it has to. Null when positions will come. Before
  /// a walk, [toRecord], it also asks whether its notice may be shown.
  Future<GpsTrouble?> prepare({bool toRecord = false});

  /// Positions until cancelled, with the screen off as well. On Android
  /// [title] and [text] stand in the notification that keeps it alive.
  Stream<Fix> watch({required String title, required String text});

  /// One position, quickly, or null. Never one that [Fix.isCurrentAt] would
  /// not let pass. Asks for permission only when [ask].
  Future<Fix?> current({bool ask = false});

  /// Positions for as long as somebody listens, while the app is in front. The
  /// first can be the last one the phone remembers, however old: look at its
  /// age. Never asks for permission, and stays silent without it.
  Stream<Fix> look();

  /// Opens the phone's own settings where [trouble] can be solved.
  Future<void> openSettings(GpsTrouble trouble);
}

final positionSourceProvider = Provider<PositionSource>(
  (ref) => GeolocatorSource(ref.watch(clockProvider)),
);

class GeolocatorSource implements PositionSource {
  const GeolocatorSource(this._clock);

  final DateTime Function() _clock;

  @override
  Future<GpsTrouble?> prepare({bool toRecord = false}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return GpsTrouble.off;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await _askThem();
    switch (permission) {
      case LocationPermission.deniedForever:
        return GpsTrouble.blocked;
      case LocationPermission.denied || LocationPermission.unableToDetermine:
        return GpsTrouble.denied;
      case LocationPermission.always || LocationPermission.whileInUse:
        break;
    }
    if (await _isRough()) {
      // Android offers the exact position when it is asked again. An iPhone
      // does not ask twice, and then only its settings help.
      await _askThem();
      if (await _isRough()) return GpsTrouble.rough;
    }
    // Only now: Android drops a question that is asked during another one. And
    // not for an SOS, where no second question may keep a position waiting.
    if (toRecord) await Phone.askToNotify();
    return null;
  }

  /// The phone puts one question at a time, and turns a second one down without
  /// showing it. So whoever wants to know meanwhile waits for the same answer.
  static Future<LocationPermission>? _question;
  static Future<LocationPermission> _askThem() =>
      _question ??= Geolocator.requestPermission().whenComplete(() => _question = null);

  static Future<bool> _isRough() async {
    try {
      return await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.reduced;
    } catch (_) {
      // A browser cannot say, and has no such switch.
      return false;
    }
  }

  /// Every position the phone has, also while it stands still: with a distance
  /// to cover first, a rest for tea would look like a lost sky. [TrackFilter]
  /// leaves out what is not walking.
  @override
  Stream<Fix> watch({required String title, required String text}) {
    // The plugin has one stream for everybody, made the way the first of them
    // asked. Whoever is only looking has to let go of theirs, or the walk would
    // be recorded without the notice that keeps it alive in the dark. They look
    // again by themselves, and then it is the stream of the walk.
    for (final end in [..._looks]) {
      end();
    }
    return Geolocator.getPositionStream(
      locationSettings: switch (defaultTargetPlatform) {
        TargetPlatform.android when !kIsWeb => _android(
          ForegroundNotificationConfig(
            notificationTitle: title,
            notificationText: text,
            notificationChannelName: 'Trek tracking',
            notificationIcon: const AndroidResource(name: 'ic_notification'),
            enableWakeLock: true,
            setOngoing: true,
          ),
        ),
        TargetPlatform.iOS when !kIsWeb => AppleSettings(
          accuracy: LocationAccuracy.best,
          activityType: ActivityType.fitness,
          showBackgroundLocationIndicator: true,
        ),
        _ => const LocationSettings(accuracy: LocationAccuracy.best),
      },
    ).map(_fix);
  }

  /// Ends every [look] that is going on. Static, for there is only one plugin.
  static final _looks = <void Function()>{};

  static AndroidSettings _android([ForegroundNotificationConfig? notice, Duration? limit]) =>
      AndroidSettings(
        accuracy: LocationAccuracy.best,
        intervalDuration: const Duration(seconds: 4),
        // Never `useMSLAltitude`: the whole app would stand still whenever the
        // satellite receiver takes its time. See [_aboveTheSea] instead.
        foregroundNotificationConfig: notice,
        timeLimit: limit,
      );

  static LocationSettings _plain([Duration? limit]) =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? _android(null, limit)
      : LocationSettings(accuracy: LocationAccuracy.best, timeLimit: limit);

  @override
  Stream<Fix> look() {
    StreamSubscription<Position>? eye;
    late final StreamController<Fix> out;
    late final void Function() end;
    end = () {
      _looks.remove(end);
      unawaited(eye?.cancel());
      if (!out.isClosed) unawaited(out.close());
    };
    Future<void> open() async {
      if (!await Geolocator.isLocationServiceEnabled() ||
          !_isAllowed(await Geolocator.checkPermission())) {
        return end();
      }
      final last = await _lastKnown();
      // Nobody may ask the plugin for a stream that nobody wants any more: it
      // would be kept for the next who asks.
      if (out.isClosed) return;
      if (last != null) out.add(last);
      eye = Geolocator.getPositionStream(locationSettings: _plain())
          .listen((position) => out.add(_fix(position)), onError: out.addError, onDone: end);
    }

    out = StreamController(
      onListen: () {
        _looks.add(end);
        open().catchError((Object error) {
          if (!out.isClosed) out.addError(error);
          end();
        });
      },
      onCancel: end,
    );
    return out.stream;
  }

  static bool _isAllowed(LocationPermission permission) =>
      permission == LocationPermission.always || permission == LocationPermission.whileInUse;

  static Future<Fix?> _lastKnown() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      return last == null ? null : _fix(last);
    } catch (_) {
      // Browsers remember nothing.
      return null;
    }
  }

  @override
  Future<Fix?> current({bool ask = false}) async {
    Fix? found;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) permission = await _askThem();
      if (!_isAllowed(permission)) return null;
      found = _fix(
        await Geolocator.getCurrentPosition(locationSettings: _plain(const Duration(seconds: 12))),
      );
    } catch (_) {
      // No sky, no Play services, a web page without https: all the same to
      // whoever asked.
      found = await _lastKnown();
    }
    return found != null && found.isCurrentAt(_clock()) ? found : null;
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
    // The phone hands it over in Greenwich time, and it is read out in India.
    at: position.timestamp.toLocal(),
    altitudeM: _aboveTheSea(position),
  );

  /// What Android calls the altitude is measured from the sea on some phones and
  /// from the ellipsoid on others. So only the height that is always from the
  /// ellipsoid counts, and how far the sea lies under it is known.
  static double? _aboveTheSea(Position position) {
    if (position is! AndroidPosition) return position.hasAltitude ? position.altitude : null;
    final height = position.ellipsoidAltitude;
    return height == null ? null : height + SeaLevel.under(position.latitude, position.longitude);
  }
}
